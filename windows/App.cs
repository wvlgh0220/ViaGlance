using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Threading;

[assembly: AssemblyTitle("ViaGlance")]
[assembly: AssemblyProduct("ViaGlance")]
[assembly: AssemblyCompany("Steven Lee")]
[assembly: AssemblyVersion("1.5.0.0")]
[assembly: AssemblyFileVersion("1.5.0.0")]

namespace ViaGlance {
    internal static class Program {
        [STAThread]
        static int Main(string[] args) {
            var online=args.Length==1 && args[0]=="--public-check";
            var test=args.Length==1 && args[0]=="--self-test";
            try {
                ServicePointManager.DefaultConnectionLimit=16;
                ServicePointManager.SecurityProtocol=SecurityProtocolType.SystemDefault;
                if(online)return Tests.PublicCheck();
                var app=new Application();
                using(var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream("Theme.xaml"))
                    app.Resources=(ResourceDictionary)XamlReader.Load(stream);
                if (test) return Tests.Run();
                return app.Run(new Dashboard(false));
            } catch(Exception ex) {
                if(test || online) {
                    Directory.CreateDirectory("reports");
                    File.AppendAllText(@"reports\results.txt",ex.ToString());
                } else MessageBox.Show("ViaGlance could not start. Please check your local settings and .NET Framework 4.8 installation.\n请检查本地设置及 .NET Framework 4.8 环境。","ViaGlance");
                return 1;
            }
        }
    }

    internal partial class Dashboard:Window {
        static readonly string FilePath=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"ViaGlance","settings.json");
        readonly bool demo;
        internal Preferences prefs;
        Network client;
        internal Sample sample=new Sample();
        internal Exits exits=new Exits();
        internal History history=new History();
        internal readonly Dictionary<string,Check> results=new Dictionary<string,Check>();
        internal readonly HashSet<string> chosen=new HashSet<string>(Service.All.Take(5).Select(x=>x.Host));
        readonly List<double[]> rates=new List<double[]>();
        readonly DispatcherTimer timer=new DispatcherTimer {Interval=TimeSpan.FromSeconds(1)};
        DateTime lastAttempt=DateTime.MinValue,previousTime;
        long lastDown,lastUp;
        bool busy,polling,hasSample,closed,settingsError;
        int generation;
        int page,filter;
        string query="",openKey="";
        bool Narrow => (ActualWidth>0 ? ActualWidth:Width)<780;
        bool compact,shortWindow;
        bool Paused => (client.Configured && !sample.Config.Connected) || (prefs.RequireProfile && !sample.Config.Fixed);
        string L(string en,string zh) => prefs.L(en,zh);
        public Dashboard(bool preview) {
            demo=preview;
            prefs=demo ? new Preferences():Preferences.Read(FilePath);
            client=new Network(prefs.Controller,"");
            Title="ViaGlance"; Width=Math.Min(1060,SystemParameters.WorkArea.Width);
            Height=Math.Min(800,SystemParameters.WorkArea.Height);
            WindowStartupLocation=WindowStartupLocation.CenterScreen;
            MinWidth=488;MinHeight=455;
            Background=B("#F6F8FC"); Foreground=B(Ink);
            FontFamily=new FontFamily("Segoe UI, Microsoft YaHei UI"); FontSize=13;
            UseLayoutRounding=true;SnapsToDevicePixels=true;
            compact=Narrow;shortWindow=Height<600;
            Build();
            SizeChanged+=(s,e)=>{if(Narrow!=compact || shortWindow!=(ActualHeight<600)){compact=Narrow;shortWindow=ActualHeight<600;Build();}};
            KeyDown+=(s,e)=>{
                if(Keyboard.Modifiers==(ModifierKeys.Control|ModifierKeys.Shift) && e.Key==Key.H){HideIPs();e.Handled=true;}
                if(Keyboard.Modifiers==ModifierKeys.Control && e.Key==Key.R){Run(null);e.Handled=true;}
            };
            Closed+=(s,e)=>{closed=true;timer.Stop();};
            if(!demo) {
                timer.Tick+=(s,e)=>Poll();
                Loaded+=(s,e)=>{timer.Start();Poll();};
            }
        }
        void Save() {
            if(demo)return;
            try {prefs.Save(FilePath);settingsError=false;}
            catch {settingsError=true;Status();}
        }
        void InvalidateData() {
            generation++; lastAttempt=DateTime.MinValue; previousTime=DateTime.MinValue;
            history=new History();rates.Clear();results.Clear();exits=new Exits();openKey="";
        }
        void ChangeController(int port,string token) {
            prefs.Controller=port;
            client=new Network(port,token);
            InvalidateData();sample=new Sample();hasSample=false;
            Save();page=0;Build();Poll();
        }
        async void Poll() {
            if(polling || demo || closed)return;
            polling=true;
            var network=client;
            try {
                Sample s=await Task.Run(()=>network.Poll());
                if(network!=client || closed)return;
                bool switched=!hasSample || s.Config.Key!=sample.Config.Key;
                if(switched) InvalidateData();
                hasSample=true;sample=s;
                var now=DateTime.UtcNow;
                if(previousTime!=DateTime.MinValue) {
                    double duration=(now-previousTime).TotalSeconds;
                    if(duration>0 && duration<=6) rates.Add(new[]{Math.Max(0,s.Down-lastDown)/duration,Math.Max(0,s.Up-lastUp)/duration,(double)now.Ticks});
                    if(duration>6){InvalidateData();switched=true;}
                }
                rates.RemoveAll(x=>x[2]<now.AddSeconds(-60).Ticks);
                lastDown=s.Down;lastUp=s.Up;previousTime=now;
                history.Add(s.Rows,now,prefs.Minutes);
                Update(page==0 || switched);
                if(!busy && !Paused && sample.Config.Connected && (lastAttempt==DateTime.MinValue ||
                    prefs.Seconds>0 && (now-lastAttempt).TotalSeconds>=prefs.Seconds)) Run(null);
            } catch {
                InvalidateData(); sample=new Sample();hasSample=false;Update();
            } finally {polling=false;}
        }
        async void Run(Service[] targets) {
            if (demo || closed || busy || !hasSample || Paused || (targets!=null && (!sample.Config.Connected || targets.Length==0))) return;
            var config=sample.Config;
            var network=client;
            var ticket=generation;
            var expected=prefs.Expected;
            bool skip=prefs.SkipGeo, zh=prefs.Chinese;
            busy=true;lastAttempt=DateTime.UtcNow;
            exits=new Exits();
            if (targets!=null) foreach(var t in targets) results.Remove(t.Host);
            Update();
            try {
                var fresh=await Task.Run(()=>network.Measure(config,skip,zh));
                if(fresh==null || ticket!=generation || closed) return;
                if(targets!=null) {
                    var checks=await Task.Run(()=>network.CheckSites(config,targets,fresh,expected));
                    if(checks==null || ticket!=generation || closed) return;
                    foreach(var r in checks) results[r.Key]=r.Value;
                }
                exits=fresh;
            } catch {if(ticket==generation) exits=new Exits();}
            finally {busy=false;if(!closed)Update();}
        }
        void Pin(string host) {
            if(!prefs.Pins.Remove(host)) prefs.Pins.Add(host);
            Save();RenderList();
        }
        void Move(string host,int delta) {
            int i=prefs.Pins.IndexOf(host);
            if(i<0 || i+delta<0 || i+delta>=prefs.Pins.Count) return;
            prefs.Pins.RemoveAt(i);prefs.Pins.Insert(i+delta,host);Save();RenderList();
        }
        void HideIPs(){prefs.Hide=!prefs.Hide;query="";openKey="";Save();Build();}
        internal void Go(int index) {page=index;query="";filter=0;Build();}
        void Update(bool refreshRows=true) {
            if(page!=2) {
                Cards(); Speed();
                if(refreshRows && Mouse.LeftButton!=MouseButtonState.Pressed) RenderList();
            }
            Status();
        }
        static string Volume(double value) {
            return value>=1048576 ? (value/1048576).ToString("0.00")+" MB" : value>=1024 ?
                (value/1024).ToString("0")+" KB" : value.ToString("0")+" B";
        }
    }
}
