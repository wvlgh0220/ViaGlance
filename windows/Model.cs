using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

namespace ViaGlance {
    public sealed class Preferences {
        public string Language = "system", Expected = "";
        public bool Hide, Full, RequireProfile, SkipGeo;
        public int Seconds = 60, Minutes = 3, Controller;
        public List<string> Pins = new List<string>();
        public bool Chinese => Language == "zh" || (Language == "system" && CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "zh");
        public string L(string en, string zh) => Chinese ? zh : en;
        public string Mask(string ip) {
            if (String.IsNullOrWhiteSpace(ip)) return "—";
            if (!Hide) return ip;
            var p = ip.Split('.');
            return !Full && p.Length == 4 && IP(ip) != "" ? p[0]+".•••.•••."+p[3] : "•••.•••.•••.•••";
        }
        public static string IP(string text) {
            IPAddress ip;
            text = (text ?? "").Trim();
            if (!IPAddress.TryParse(text,out ip) || text.Contains("%") || text.Contains("[") || text.Contains("]")) return "";
            if (ip.AddressFamily == AddressFamily.InterNetwork && ip.ToString()!=text) return "";
            return ip.ToString();
        }
        public static string Digest(string text) {
            using (var h = SHA256.Create()) return BitConverter.ToString(h.ComputeHash(Encoding.UTF8.GetBytes(text))).Replace("-","");
        }
        public static Preferences Read(string path) {
            if (!File.Exists(path)) return new Preferences();
            var p = new JavaScriptSerializer().Deserialize<Preferences>(File.ReadAllText(path));
            if (p==null || p.Pins==null || p.Expected==null || p.Controller<0 || p.Controller>65535 ||
                !new[]{0,30,60,180}.Contains(p.Seconds) || !new[]{1,3,5,10}.Contains(p.Minutes)) throw new InvalidDataException();
            return p;
        }
        public void Save(string path) {
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            var file = path + "." + Guid.NewGuid().ToString("N");
            File.WriteAllText(file, new JavaScriptSerializer().Serialize(this));
            if (File.Exists(path)) File.Replace(file,path,null); else File.Move(file,path);
        }
    }

    internal sealed class Service {
        public string En, Zh, Host;
        public bool China;
        public string[] Domains;
        public string Name(Preferences p) => p.L(En,Zh);
        public bool Search(string q) => Match(q,En,Zh,Host,String.Join(" ",Domains));
        public static bool Match(string q, params string[] values) => String.IsNullOrWhiteSpace(q) ||
             values.Any(x => (x??"").IndexOf(q.Trim(),StringComparison.OrdinalIgnoreCase)>=0);
        public static readonly List<Service> All = Load();
        static List<Service> Load() {
            var list = new List<Service>();
            using (var r = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("services.tsv"))) {
                string line;
                while ((line=r.ReadLine())!=null) {
                    var f=line.Split('\t');
                    list.Add(new Service{ En=f[0],Zh=f[1],Host=f[2],China=f[3]=="cn",Domains=f[4].Split(' ') });
                }
            }
            return list;
        }
        public static Service Find(string host) {
            host=host.ToLowerInvariant().TrimEnd('.');
            // Prefer a specific host such as mail.google.com over its parent service.
            return All.SelectMany(s=>s.Domains.Select(d=>new {s,d}))
                .Where(x=>host==x.d || host.EndsWith("."+x.d,StringComparison.Ordinal))
                .OrderByDescending(x=>x.d.Length).Select(x=>x.s).FirstOrDefault();
        }
        public static bool ValidPin(string host) => host.Length<=253 && host.Contains(".") &&
            Uri.CheckHostName(host)==UriHostNameType.Dns && Regex.IsMatch(host,@"^[a-z0-9.-]+$") && Preferences.IP(host)=="";
    }

    internal enum PathType { Unknown, Direct, Proxy, Fixed, Blocked }
    internal sealed class Hop {
        public PathType Kind;
        public string Node="";
        public bool Allowed => Kind==PathType.Direct || Kind==PathType.Proxy || Kind==PathType.Fixed;
        public string Key => Kind + "|" + (Kind==PathType.Direct ? "" : Node);
        public static Hop From(string[] chain) {
            string node=chain.FirstOrDefault()??"";
            var kind=node=="" || node=="PASS" ? PathType.Unknown :
                chain.Any(x=>x.StartsWith("REJECT",StringComparison.Ordinal)) ? PathType.Blocked :
                node=="DIRECT" ? PathType.Direct :
                chain.Contains(Setup.Group) && node.StartsWith("209 · ",StringComparison.Ordinal) ? PathType.Fixed : PathType.Proxy;
            return new Hop{ Kind=kind, Node=node };
        }
        public string Label(Preferences p) {
            switch(Kind) {
                case PathType.Direct:return p.L("Direct","直连");
                case PathType.Proxy:return p.L("Proxy","代理");
                case PathType.Fixed:return p.L("Fixed exit","固定线路");
                case PathType.Blocked:return p.L("Blocked","已拦截");
                default:return p.L("Unknown","未识别");
            }
        }
    }

    internal sealed class Setup {
        public const string Group="中转线路 · 固定 209";
        public int Port;
        public string Mode="", Relay="", Policy="", Adapter="", Revision="";
        public bool Fixed, Connected;
        public string Key => String.Join("\n",Adapter,Mode,Port,Relay,Connected,Fixed,Revision);
        public bool Accept(Hop h,bool china) => h!=null && h.Allowed && (!Fixed ||
            (china ? h.Kind==PathType.Direct : h.Kind==PathType.Fixed && h.Node==Relay));
        public static string DisplayNode(string node, Preferences p) {
            if (p.Hide) return p.L("Hidden","已隐藏");
            if (String.IsNullOrEmpty(node)) return "—";
            if (node.Contains("://") || node.IndexOfAny(new[]{'@','?','\n','\r'})>=0) return p.L("Custom","自定义");
            string v=node.Replace("209 · ","");
            if (p.Chinese) v=v.Replace("Tokyo","东京 ").Replace("HongKong","香港 ").Replace("LosAngeles","洛杉矶 ")
                .Replace("California","加州 ").Replace("Frankfurt","法兰克福 ").Replace("Singapore","新加坡 ");
            return v;
        }
    }

    internal sealed class Connection {
        public string Id="", Host="", App="", Source="";
        public Hop Route=new Hop();
        public long Down, Up;
        public bool Own => App.Equals("ViaGlance",StringComparison.OrdinalIgnoreCase);
    }

    internal sealed class Visit {
        public Service Service;
        public string App, Host;
        public Hop Route;
        public long Up, Down;
        public DateTime Last;
        public List<string> Hosts;
        public string Pin => Service?.Host ?? Host;
        public string Name(Preferences p) => Service?.Name(p) ?? (p.Hide && Preferences.IP(Host)!="" ? p.Mask(Host) : Host);
    }
    internal sealed class History {
        readonly Dictionary<string,Visit> entries = new Dictionary<string,Visit>();
        Dictionary<string,long> counters = new Dictionary<string,long>();
        public void Add(IEnumerable<Connection> rows,DateTime now,int minutes) {
            var next=new Dictionary<string,long>();
            foreach(var r in rows) {
                if (r.Own || r.Host=="" || r.Id=="" || r.Up+r.Down<=0) continue;
                next[r.Id]=r.Up+r.Down;
                long old;
                if (counters.TryGetValue(r.Id,out old) && old==r.Up+r.Down) continue;
                entries[r.Id]=new Visit{Service=Service.Find(r.Host),App=r.App,Host=r.Host,Route=r.Route,Down=r.Down,Up=r.Up,Last=now};
            }
            counters=next;
            foreach(var key in entries.Where(x=>now-x.Value.Last>TimeSpan.FromMinutes(minutes)).Select(x=>x.Key).ToArray()) entries.Remove(key);
            if (entries.Count>3000)
                foreach(var key in entries.OrderByDescending(x=>x.Value.Last).Skip(3000).Select(x=>x.Key).ToArray()) entries.Remove(key);
        }
        public List<Visit> Groups() => entries.Values.GroupBy(v=>new {v.Pin,v.App,v.Route.Key})
            .Select(g=> {
                var v=g.OrderByDescending(x=>x.Last).First();
                return new Visit{Service=v.Service,Host=v.Host,App=v.App,Last=v.Last,Route=v.Route,
                    Up=g.Sum(x=>x.Up),Down=g.Sum(x=>x.Down),Hosts=g.Select(x=>x.Host).Distinct().ToList()};
            }).OrderByDescending(x=>x.Last).ToList();
    }

    internal sealed class Reading {
        public string IP="", Place="";
        public Hop Route;
        public int Ms;
    }
    internal sealed class Pair {
        public Reading A=new Reading(), B=new Reading();
        public bool Conflict => A.IP!="" && B.IP!="" && A.IP!=B.IP;
        public bool Confirmed => A.IP!="" && A.IP==B.IP && ((A.Route==null && B.Route==null) ||
            (A.Route!=null && B.Route!=null && A.Route.Allowed && A.Route.Key==B.Route.Key));
        public string IP => Confirmed ? A.IP : "";
        public string Place => Confirmed ? (A.Place!="" ? A.Place : B.Place) : "";
        public bool Matches(string expected) => expected!="" && Confirmed && Preferences.Digest(IP)==expected;
        public bool Wrong(string expected) => expected!="" && new[]{A,B}.Any(r=>r.IP!="" && Preferences.Digest(r.IP)!=expected);
        public bool Covers(Hop h) => Confirmed && h!=null && h.Allowed && A.Route!=null && A.Route.Key==h.Key;
        public string Delay => new[]{A,B}.Where(r=>r.IP!="").Select(r=>r.Ms).OrderBy(i=>i).Select(i=>i+" ms").FirstOrDefault()??"—";
    }
    internal sealed class Exits {
        public Pair China=new Pair(), Global=new Pair();
        public DateTime Time;
        public string Estimate(Hop h) {
            var ips=new[]{China,Global}.Where(r=>r.Covers(h)).Select(r=>r.IP).Distinct().ToList();
            return ips.Count==1 ? ips[0] : "";
        }
    }

    internal sealed class Check {
        public Hop Route;
        public string IP="", En="", Zh="";
        public int Severity=1;
        public DateTime Time=DateTime.Now;
        public string Label(Preferences p) => p.L(En,Zh);
        public static Check Result(Service site,Hop route,Setup setup,Exits exits,string expected) {
            var c=new Check{Route=route};
            if (route==null) { c.En="Not observed"; c.Zh="未捕捉到"; }
            else if (!setup.Accept(route,site.China)) { c.En="Check route"; c.Zh="线路异常"; c.Severity=2; }
            else if ((c.IP=exits.Estimate(route))=="") { c.En="Unverified"; c.Zh="待核对"; }
            else if (!site.China && expected!="" && Preferences.Digest(c.IP)!=expected) { c.En="Mismatch"; c.Zh="地址不同"; c.Severity=2; }
            else { c.En=site.China || expected=="" ? "Route OK":"IP match"; c.Zh=site.China || expected=="" ? "线路已核对":"地址匹配"; c.Severity=0; }
            return c;
        }
    }
}
