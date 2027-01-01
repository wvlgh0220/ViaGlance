using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace ViaGlance {
    internal static class Tests {
        static int passed;
        static readonly string log=@"reports\results.txt";
        static void Assert(bool value,string name) {
            if(!value)throw new InvalidOperationException(name);
            File.AppendAllText(log,"OK "+(++passed)+" "+name+"\n");
        }
        static void Render(Dashboard w,string file) {
            w.UpdateLayout();
            w.Dispatcher.Invoke(DispatcherPriority.ApplicationIdle,new Action(()=>{}));
            w.UpdateLayout();
            var v=(FrameworkElement)w.Content;
            Assert(v.ActualWidth>=400 && v.ActualHeight>=300,file+" window dimensions");
            var pixels=new RenderTargetBitmap((int)v.ActualWidth,(int)v.ActualHeight,96,96,PixelFormats.Pbgra32);
            pixels.Render(v);
            var px=new byte[4];
            pixels.CopyPixels(new Int32Rect(pixels.PixelWidth-1,pixels.PixelHeight-1,1,1),px,4,0);
            Assert(px[3]==255,file+" fully rendered");
            var png=new PngBitmapEncoder();
            png.Frames.Add(BitmapFrame.Create(pixels));
            using(var f=File.Create("reports/"+file+".png"))png.Save(f);
        }
        static IEnumerable<T> Find<T>(DependencyObject o) where T:DependencyObject {
            if(o is T)yield return (T)o;
            for(int i=0;i<VisualTreeHelper.GetChildrenCount(o);i++)
                foreach(var child in Find<T>(VisualTreeHelper.GetChild(o,i)))yield return child;
        }
        static void ControllerFixture() {
            // A private, short-lived loopback fixture. No real client or external site is contacted.
            var listener=new TcpListener(IPAddress.Loopback,0);
            listener.Start();
            try {
                var responses=new Dictionary<string,string> {
                    {"configs","{\"mixed-port\":7890,\"mode\":\"rule\"}"},
                    {"proxies","{\"proxies\":{\"GLOBAL\":{\"now\":\"Demo\"}}}"},
                    {"connections","{\"connections\":[{\"id\":\"a\",\"metadata\":{\"process\":\"chrome.exe\",\"sourcePort\":\"50100\",\"host\":\"chatgpt.com\"},\"download\":144,\"chains\":[\"Demo\"]}],\"downloadTotal\":144}"}
                };
                var fixture=Task.Run(()=>{
                    for(int i=0;i<3;i++) using(var sock=listener.AcceptTcpClient()) using(var s=sock.GetStream()){
                        sock.ReceiveTimeout=4000;
                        var reader=new StreamReader(s,Encoding.ASCII);
                        var req=reader.ReadLine().Split(' ');
                        if(req[0]!="GET")throw new InvalidDataException();
                        while(!String.IsNullOrEmpty(reader.ReadLine())){}
                        string body=responses[req[1].Substring(1)];
                        var bytes=Encoding.ASCII.GetBytes("HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: "+body.Length+"\r\n\r\n"+body);
                        s.Write(bytes,0,bytes.Length);
                    }
                });
                var api=new Network(((IPEndPoint)listener.LocalEndpoint).Port,"");
                var state=api.Poll();
                Assert(fixture.Wait(5000) && state.Config.Connected && state.Config.Port==7890,"Local read-only controller");
                Assert(state.Rows.Count==1 && state.Rows[0].App=="Chrome" && state.Rows[0].Source=="50100" && state.Down==144,"Connection and counter parsing");
            } finally {listener.Stop();}
        }
        // Explicit smoke test for the Windows runner. Never save addresses in reports.
        public static int PublicCheck() {
            Directory.CreateDirectory("reports");
            var api=new Network(0,"");
            var data=api.Measure(api.Poll().Config,true,false);
            int successful=data==null ? 0 : new[]{data.China.A,data.China.B,data.Global.A,data.Global.B}.Count(x=>x.IP!="");
            File.WriteAllText(@"reports\public.txt","Valid public IP responses: "+successful+"/4. No addresses recorded.");
            return successful>0 ? 0:1;
        }
        public static int Run() {
            Directory.CreateDirectory("reports");
            File.WriteAllText(log,"ViaGlance Windows offline checks\n");
            var p=new Preferences{Language="en",Hide=true};
            Assert(Service.All.Count==32 && Service.All.Select(x=>x.Host).Distinct().Count()==32,"Service catalog");
            Assert(Service.All.All(x=>Service.ValidPin(x.Host) && Service.Find(x.Host)==x),"Built-in targets");
            Assert(Service.Find("mail.google.com").En=="Gmail","Specific domain");
            Assert(Service.Find("www.douyin.com").Search("抖音"),"Chinese search");
            Assert(Service.Find("www.douyin.com").Search("Douyin"),"English search");
            Assert(Service.Find("notdouyin.com")==null && Service.Find("chatgpt.com.invalid")==null,"Domain boundary");
            Assert(!Service.ValidPin("https://x.io") && !Service.ValidPin("203.0.113.10"),"Custom pins");
            const string ip="203.0.113.10",other="198.51.100.20";
            Assert(p.Mask(ip)=="203.•••.•••.10","Partial masking");
            Assert(p.Mask("2001:db8::1")=="•••.•••.•••.•••","Full IPv6 masking");
            p.Full=true; Assert(!p.Mask(ip).Contains("203"),"Full mask");
            Assert(Preferences.IP("100")=="" && Preferences.IP("bad")=="" && Preferences.IP(ip)==ip,"IP validation");
            var d=Hop.From(new[]{"DIRECT"});
            var r=Hop.From(new[]{"Demo Tokyo","Auto"});
            var r2=Hop.From(new[]{"Demo London","Auto"});
            Assert(d.Kind==PathType.Direct && r.Kind==PathType.Proxy,"Route type");
            Assert(!Hop.From(new[]{"REJECT"}).Allowed && !Hop.From(new string[0]).Allowed,"Rejected and unknown");
            var f=Hop.From(new[]{"209 · Tokyo2",Setup.Group});
            Assert(f.Kind==PathType.Fixed && Hop.From(new[]{"209 · Tokyo2"}).Kind==PathType.Proxy,"Fixed group validation");
            var cfg=new Setup{Connected=true,Mode="rule",Adapter="demo",Fixed=true,Relay=f.Node};
            Assert(cfg.Accept(f,false) && !cfg.Accept(d,false) && cfg.Accept(d,true) && !cfg.Accept(r,true),"Fixed checks");
            var a=new Reading{IP=ip,Route=r,Place="US",Ms=237};
            var b=new Reading{IP=other,Route=d,Place="CN",Ms=32};
            var exits=new Exits{Global=new Pair{A=a,B=a},China=new Pair{A=b,B=b},Time=DateTime.Now};
            Assert(exits.Estimate(r)==ip && exits.Estimate(d)==other && exits.Estimate(r2)=="","Infer only matching path");
            Assert(new Pair{A=a,B=b}.Conflict,"Conflicting checks");
            Assert(!new Pair{A=a}.Confirmed,"One provider unavailable");
            Assert(!new Pair{A=a,B=new Reading{Route=r2,IP=ip}}.Confirmed,"Different hops with equal IPs");
            Assert(new Exits{China=exits.China,Global=new Pair{A=new Reading{Route=d,IP=ip},B=new Reading{Route=d,IP=ip}}}.Estimate(d)=="","Ambiguous direct IP");
            Assert(exits.Global.Matches(Preferences.Digest(ip)) && exits.Global.Wrong(Preferences.Digest(other)),"Reference check");
            var read=new Reading();
            Network.Decode(read,3,"fl=1\nip="+ip+"\nloc=US\n");
            Assert(read.IP==ip && read.Place=="US","Trace parser");
            Network.Decode(read,0,"当前 IP："+other+"  来自于：中国 北京 北京");
            Assert(read.IP==other && read.Place.StartsWith("中国"),"China parser");
            Network.Decode(read,2,"<html>403</html>");Assert(read.IP=="","Ignore error response");
            var site=Service.Find("chatgpt.com");
            Assert(Check.Result(site,r,cfg,exits,"").Severity==2,"Unexpected fixed path");
            cfg.Fixed=false;cfg.Relay="";
            Assert(Check.Result(site,r,cfg,exits,Preferences.Digest(ip)).Severity==0,"Matched address");
            Assert(Check.Result(site,null,cfg,exits,"").IP=="","Unobserved route");
            var h=new History();
            var now=DateTime.UtcNow;
            var rows=new[]{
                new Connection{Id="a",Host="chatgpt.com",App="ChatGPT",Route=r,Up=210,Down=4003},
                new Connection{Id="b",Host="cdn.oaistatic.com",App="ChatGPT",Route=r,Down=7000},
                new Connection{Id="c",Host="chatgpt.com",App="ChatGPT",Route=d,Up=9},
                new Connection{Id="d",Host="www.douyin.com",App="Chrome",Route=d,Up=12,Down=19000},
                new Connection{Id="e",Host="www.xiaohongshu.com",App="Chrome",Route=d,Down=17000},
                new Connection{Id="f",Host="gemini.google.com",App="Edge",Route=r,Down=15000},
                new Connection{Id="g",Host="api.ipify.org",App="ViaGlance",Route=r,Down=150}
            };
            h.Add(rows,now,3);
            Assert(h.Groups().Count==5 && h.Groups().Any(x=>x.Down==11003),"Group by service, app and route");
            h.Add(rows,now.AddMinutes(4),3);Assert(h.Groups().Count==0,"Idle history expires");
            p.Pins.AddRange(new[]{"chatgpt.com","www.douyin.com"});
            p.Full=false;p.Expected=Preferences.Digest(ip);
            string file=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N")+".json");
            try {
                p.Save(file);p.Save(file);
                var copy=Preferences.Read(file);
                Assert(copy.Language=="en" && copy.Hide && !copy.Full && copy.Pins.SequenceEqual(p.Pins),"Saved preferences");
                Assert(!File.ReadAllText(file).Contains(ip),"No raw reference address");
            } finally {File.Delete(file);}
            ControllerFixture();
            var proxies=new Dictionary<string,object> {
                {Setup.Group,new Dictionary<string,object> {{"now","Best"}}},
                {"Best", new Dictionary<string,object> {{"type","URLTest"},{"now",f.Node}}}
            };
            var settings=Network.FromConfig(new Dictionary<string,object>{{"mixed-port",7890},{"mode","rule"}},
                new Dictionary<string,object>{{"proxies",proxies}},"test");
            Assert(settings.Fixed && settings.Relay==f.Node && settings.Policy=="urltest","Resolve nested fixed relay");
            Assert(!new Network(0,"").Poll().Config.Connected,"Basic mode");
            Application.Current.ShutdownMode=ShutdownMode.OnExplicitShutdown;
            var window=new Dashboard(true){Width=1030,Height=780,ShowInTaskbar=false};
            window.prefs=p;window.sample.Config=cfg;window.exits=exits;
            window.history.Add(rows.Where(x=>x.Id!="c"),now,3);
            window.DemoData();
            window.results[site.Host]=Check.Result(site,r,cfg,exits,p.Expected);
            var douyin=Service.Find("www.douyin.com");
            window.results[douyin.Host]=Check.Result(douyin,d,cfg,exits,p.Expected);
            window.Go(0);window.Show();
            Render(window,"live");
            Assert(!Find<TextBlock>(window).Any(t=>t.Text.Contains(ip) || t.Text.Contains(other)),"Masked live cells");
            Assert(Find<TextBlock>(window).Any(t=>t.Text=="ChatGPT"),"Visible service");
            window.Go(1);Render(window,"checks");
            window.Go(2);Render(window,"settings");
            var combo=Find<ComboBox>(window).First();
            combo.SelectedIndex=2;
            Assert(p.Chinese,"Switch language in UI");
            window.Width=540;window.Height=660;window.Go(0);Render(window,"compact");
            window.Go(1);Render(window,"compact-checks");
            window.Go(2);Render(window,"compact-settings");
            Assert(Find<TextBlock>(window).Any(t=>t.Text=="语言与显示"),"Chinese settings");
            window.Close();
            File.AppendAllText(log,"PASS "+passed+" checks\n");
            return 0;
        }
    }
    internal partial class Dashboard {
        internal void DemoData() {
            if(!demo)throw new InvalidOperationException();
            hasSample=true;
            for(int i=0;i<60;i++) rates.Add(new[]{1500000+600000*Math.Sin(i*.42)+230000*Math.Cos(i*.85),240000+90000*Math.Cos(i*.7),(double)DateTime.UtcNow.AddSeconds(i-60).Ticks});
        }
    }
}
