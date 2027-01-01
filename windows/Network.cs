using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Security;
using System.Net.Sockets;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using Json = System.Collections.Generic.Dictionary<string,object>;

namespace ViaGlance {
    internal sealed class Sample {
        public string Interface="", Network="";
        public long Down,Up;
        public Setup Config=new Setup();
        public List<Connection> Rows=new List<Connection>();
        public static Sample Local() {
            var result=new Sample();
            try {
                var nic=NetworkInterface.GetAllNetworkInterfaces().Where(n=>n.OperationalStatus==OperationalStatus.Up &&
                    n.NetworkInterfaceType!=NetworkInterfaceType.Loopback && n.NetworkInterfaceType!=NetworkInterfaceType.Tunnel)
                    .OrderByDescending(n=>n.GetIPProperties().GatewayAddresses.Count>0)
                    .ThenByDescending(n=>n.NetworkInterfaceType==NetworkInterfaceType.Wireless80211)
                    .ThenBy(n=>n.Id).FirstOrDefault();
                if (nic==null) return result;
                var ips=nic.GetIPProperties();
                result.Interface=nic.Name;
                result.Network=nic.Id+"|"+String.Join(",",ips.UnicastAddresses.Select(a=>a.Address.ToString()).OrderBy(a=>a))
                    +"|"+String.Join(",",ips.GatewayAddresses.Select(a=>a.Address.ToString()));
                var stats=nic.GetIPStatistics();
                result.Down=stats.BytesReceived;
                result.Up=stats.BytesSent;
            } catch (NetworkInformationException) {}
            return result;
        }
    }

    // All controller reads go to a single user-specified loopback address. There is no discovery or write API.
    internal sealed class Network {
        readonly int controller;
        readonly string token;
        public Network(int port,string sessionKey) {
            controller=port; token=sessionKey??"";
        }
        public bool Configured => controller>0;
        static string ReadText(Stream input,int limit) {
            using (var reader=new StreamReader(input,Encoding.UTF8)) {
                var data=new StringBuilder();
                var buf=new char[4096];
                int n;
                while ((n=reader.Read(buf,0,buf.Length))>0) {
                    if (data.Length+n>limit) throw new InvalidDataException();
                    data.Append(buf,0,n);
                }
                return data.ToString();
            }
        }
        static Json Parse(string json) => new JavaScriptSerializer { MaxJsonLength=16*1024*1024,RecursionLimit=64 }.DeserializeObject(json) as Json ?? new Json();
        static object Get(Json j,string k) { object v; return j!=null && j.TryGetValue(k,out v)?v:null; }
        static string Str(Json j,string k) => Convert.ToString(Get(j,k))??"";
        static long Num(Json j,string k) { long value; return long.TryParse(Str(j,k),out value)?value:0; }
        static object[] Arr(Json j,string k) => Get(j,k) as object[] ?? new object[0];
        Json Read(string path) {
            if (!Configured || !(path=="configs" || path=="connections" || path=="proxies")) throw new InvalidOperationException();
            var req=(HttpWebRequest)WebRequest.Create("http://127.0.0.1:"+controller+"/"+path);
            req.AllowAutoRedirect=false; req.Proxy=null; req.Timeout=1800; req.ReadWriteTimeout=1800;
            req.CachePolicy=new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.BypassCache);
            if (token!="") req.Headers[HttpRequestHeader.Authorization]="Bearer "+token;
            using (var res=req.GetResponse()) return Parse(ReadText(res.GetResponseStream(),16*1024*1024));
        }
        static string Process(string app) {
            if (app=="") return "";
            app=app.Split('\\','/').Last();
            if (app.EndsWith(".exe",StringComparison.OrdinalIgnoreCase)) app=app.Substring(0,app.Length-4);
            switch(app.ToLowerInvariant()) {
                case "chrome":return "Chrome";
                case "msedge":return "Edge";
                case "firefox":return "Firefox";
                default:return app;
            }
        }
        internal static List<Connection> Connections(Json json) {
            var list=new List<Connection>();
            foreach(var c in Arr(json,"connections").OfType<Json>()) {
                var m=Get(c,"metadata") as Json;
                if(m==null || Str(m,"type")=="Inner") continue;
                string host=Str(m,"host");
                if (host=="") host=Str(m,"sniffHost");
                if (host=="") host=Str(m,"destinationIP");
                string app=Str(m,"process");
                if(app=="") app=Str(m,"processPath");
                list.Add(new Connection{Id=Str(c,"id"),App=Process(app),Host=host.TrimEnd('.').ToLowerInvariant(),
                    Source=Str(m,"sourcePort"),Route=Hop.From(Arr(c,"chains").OfType<string>().ToArray()),
                    Up=Num(c,"upload"),Down=Num(c,"download")});
            }
            return list;
        }
        internal static Setup FromConfig(Json cfg,Json groups,string network) {
            int mixed=(int)Num(cfg,"mixed-port");
            if (mixed==0) mixed=(int)Num(cfg,"port");
            if (mixed<1 || mixed>65535) throw new InvalidDataException();
            var proxies=Get(groups,"proxies") as Json;
            if (proxies==null) throw new InvalidDataException();
            string mode=Str(cfg,"mode").ToLowerInvariant();
            bool special=mode=="rule" && proxies.ContainsKey(Setup.Group);
            string relay=special ? Setup.Group : mode=="global" ? "GLOBAL":"";
            var policy="";
            for(int i=0;i<12 && relay!="";i++) {
                var group=Get(proxies,relay) as Json;
                var next=Str(group,"now");
                if (next=="" || next==relay) break;
                var type=Str(group,"type").ToLowerInvariant();
                if (type=="fallback" || type=="urltest" || type=="loadbalance") policy=type;
                relay=next;
            }
            var revision=String.Join("|",proxies.OrderBy(x=>x.Key).Where(x=>Str(x.Value as Json,"now")!="")
                .Select(x=>x.Key+"="+Str(x.Value as Json,"now")));
            return new Setup{Port=mixed,Mode=mode,Connected=true,Adapter=network,Relay=relay,Policy=policy,
                Fixed=special && relay.StartsWith("209 · ",StringComparison.Ordinal),Revision=Preferences.Digest(revision)};
        }
        Setup Current(string network) => FromConfig(Read("configs"),Read("proxies"),network);
        public Sample Poll() {
            var s=Sample.Local();
            s.Config.Adapter=s.Network;
            if(!Configured) return s;
            try {
                var setup=Current(s.Network);
                var j=Read("connections");
                if (!j.ContainsKey("connections")) throw new InvalidDataException();
                s.Rows=Connections(j);
                s.Down=Num(j,"downloadTotal"); s.Up=Num(j,"uploadTotal");
                s.Config=setup;
            } catch (Exception) { /* Keep controller checks paused until the next successful poll. */ }
            return s;
        }
        public bool Same(Setup expected) {
            try {
                var now=Sample.Local().Network;
                return Configured ? Current(now).Key==expected.Key : !expected.Connected && now==expected.Adapter;
            } catch {return false;}
        }
        static string Line(Stream s) {
            var line=new StringBuilder();
            while (line.Length<8192) {
                int b=s.ReadByte();
                if (b<0) throw new EndOfStreamException();
                if (b==10) return line.ToString().TrimEnd('\r');
                line.Append((char)b);
            }
            throw new InvalidDataException();
        }
        static bool Headers(Stream s) {
            if (!Regex.IsMatch(Line(s),@"^HTTP/1\.[01] 200(\s|$)")) throw new IOException();
            bool chunked=false;
            for(int i=0;i<80;i++) {
                var line=Line(s);
                if(line.Length==0) return chunked;
                if(line.StartsWith("Transfer-Encoding:",StringComparison.OrdinalIgnoreCase) &&
                   line.IndexOf("chunked",StringComparison.OrdinalIgnoreCase)>=0) chunked=true;
            }
            throw new InvalidDataException();
        }
        static void Send(Stream s,string text) {
            var bytes=Encoding.ASCII.GetBytes(text);
            s.Write(bytes,0,bytes.Length);
        }
        static string Body(Stream s) {
            if (!Headers(s)) return ReadText(s,16384);
            using(var mem=new MemoryStream()) {
                for(int i=0;i<128;i++) {
                    int length=Convert.ToInt32(Line(s).Split(';')[0],16);
                    if (length==0) return Encoding.UTF8.GetString(mem.ToArray());
                    if (length<0 || mem.Length+length>16384) break;
                    for(int k=0;k<length;k++) { int b=s.ReadByte(); if(b<0) throw new EndOfStreamException(); mem.WriteByte((byte)b); }
                    if(Line(s)!="") throw new IOException();
                }
                throw new InvalidDataException();
            }
        }
        Hop Find(string host,int port) {
            for(int i=0;i<4;i++) {
                var row=Connections(Read("connections")).FirstOrDefault(c=>c.Host==host && c.Source==port.ToString());
                if(row!=null) return row.Route;
                Thread.Sleep(60);
            }
            return null;
        }
        // A null path requests only a TLS handshake. No page, session or cookies are used.
        string Through(Setup cfg,string host,string path,bool china,Reading result) {
            if (!Configured || !cfg.Connected) throw new InvalidOperationException();
            using (var client=new TcpClient()) {
                client.ReceiveTimeout=6500; client.SendTimeout=6500;
                if (!client.ConnectAsync(IPAddress.Loopback,cfg.Port).Wait(2500)) throw new TimeoutException();
                int local=((IPEndPoint)client.Client.LocalEndPoint).Port;
                using (var s=client.GetStream()) {
                    Send(s,"CONNECT "+host+":443 HTTP/1.1\r\nHost: "+host+":443\r\n\r\n");
                    Headers(s);
                    using (var tls=new SslStream(s,false)) {
                        if (!tls.AuthenticateAsClientAsync(host,null,System.Security.Authentication.SslProtocols.None,false).Wait(7500)) throw new TimeoutException();
                        result.Route=Find(host,local);
                        if (path==null || !cfg.Accept(result.Route,china)) return "";
                        Send(tls,"GET "+path+" HTTP/1.1\r\nHost: "+host+"\r\nConnection: close\r\nUser-Agent: ViaGlance/1.5\r\nAccept-Encoding: identity\r\n\r\n");
                        return Body(tls);
                    }
                }
            }
        }
        static string Basic(string host,string path) {
            var r=(HttpWebRequest)WebRequest.Create("https://"+host+path);
            r.AllowAutoRedirect=false; r.KeepAlive=false; r.Timeout=9000; r.ReadWriteTimeout=7000;
            r.UserAgent="ViaGlance/1.5";
            r.CachePolicy=new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.BypassCache);
            using(var response=(HttpWebResponse)r.GetResponse()) {
                if (response.StatusCode!=HttpStatusCode.OK) throw new IOException();
                return ReadText(response.GetResponseStream(),16384);
            }
        }
        static readonly string[] Hosts={"myip.ipip.net","ip.3322.net","api.ipify.org","www.cloudflare.com","ipwho.is"};
        internal static void Decode(Reading value,int i,string text) {
            if(i==0) {
                value.IP=Preferences.IP(Regex.Match(text,@"\b(?:\d{1,3}\.){3}\d{1,3}\b").Value);
                var pos=text.IndexOf("来自于",StringComparison.Ordinal);
                if(pos>=0) value.Place=String.Join(" · ", Regex.Matches(text.Substring(pos+3),@"[\u4e00-\u9fff]+")
                    .Cast<Match>().Select(m=>m.Value).Take(3));
            } else if(i==3) {
                value.IP=Preferences.IP(Regex.Match(text,@"(?m)^ip=([^\n]+)").Groups[1].Value);
                value.Place=Regex.Match(text,@"(?m)^loc=([A-Z]{2})").Groups[1].Value;
            } else if(i==4) {
                var j=Parse(text);
                if (!Object.Equals(Get(j,"success"),true)) return;
                value.IP=Preferences.IP(Str(j,"ip"));
                value.Place=String.Join(" · ",new[]{"country","region","city"}.Select(k=>Str(j,k)).Where(q=>q!="" && q.Length<48).Distinct());
            } else value.IP=Preferences.IP(text);
        }
        Reading Probe(Setup cfg,int i,bool zh) {
            var r=new Reading();
            var watch=Stopwatch.StartNew();
            string path=i==3 ? "/cdn-cgi/trace" : i==4 ? "/?lang="+(zh?"zh-CN":"en")+"&fields=success,ip,country,region,city":"/";
            try {
                var body=Configured ? Through(cfg,Hosts[i],path,i<2,r) : Basic(Hosts[i],path);
                Decode(r,i,body);
                r.Ms=(int)Math.Max(1,watch.ElapsedMilliseconds);
            } catch {r.IP="";}
            return r;
        }
        public Exits Measure(Setup cfg,bool skipGeo,bool zh) {
            if (!Same(cfg)) return null;
            var readings=new Reading[5];
            Parallel.For(0,skipGeo?4:5,i=>readings[i]=Probe(cfg,i,zh));
            if (!Same(cfg)) return null;
            var e=new Exits{Time=DateTime.Now,China=new Pair{A=readings[0],B=readings[1]},Global=new Pair{A=readings[2],B=readings[3]}};
            var geo=readings[4];
            if (geo!=null && geo.IP!="" && e.Global.IP==geo.IP && (!Configured || e.Global.Covers(geo.Route))) e.Global.A.Place=geo.Place;
            return e;
        }
        public Dictionary<string,Check> CheckSites(Setup cfg,Service[] sites,Exits exits,string expected) {
            if (!Configured || !cfg.Connected || !Same(cfg)) return null;
            var checks=new Dictionary<string,Check>();
            bool skip=expected!="" && !exits.Global.Matches(expected);
            foreach(var batch in sites.Select((s,i)=>new {s,i}).GroupBy(x=>x.i/4)) {
                if (!Same(cfg)) return null;
                Parallel.ForEach(batch, item=>{
                    var site=item.s;
                    if (!Service.All.Contains(site)) return;
                    var r=new Reading();
                    bool omit=skip && !site.China;
                    if(!omit) try { Through(cfg,site.Host,null,site.China,r); } catch {}
                    var result=omit ? new Check{En="Skipped",Zh="跳过检测",Severity=2} : Check.Result(site,r.Route,cfg,exits,expected);
                    lock(checks) checks[site.Host]=result;
                });
            }
            return Same(cfg)?checks:null;
        }
    }
}
