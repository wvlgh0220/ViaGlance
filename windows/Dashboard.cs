using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Input;
using System.Windows.Controls.Primitives;

namespace ViaGlance {
    internal partial class Dashboard {
        const string Ink="#12213D", Muted="#526782", Blue="#1C60D6", Green="#087B55", Purple="#7650CB",
            Red="#B62943", Amber="#9B5700", Line="#E1E8F3", Sky="#EDF4FF", Mint="#E6F8F0", Lilac="#F2EEFF";
        static readonly Dictionary<string,Brush> Brushes=new Dictionary<string,Brush>();
        static Brush B(string hex) {
            if(!Brushes.ContainsKey(hex)) {
                var b=(Brush)new BrushConverter().ConvertFromString(hex);b.Freeze();Brushes[hex]=b;
            }
            return Brushes[hex];
        }
        static TextBlock T(string text,double size=13,string color=Ink,bool heavy=false,bool wrap=false) {
            return new TextBlock {Text=text,FontSize=size,Foreground=B(color),VerticalAlignment=VerticalAlignment.Center,
                FontWeight=heavy?FontWeights.SemiBold:FontWeights.Normal,TextWrapping=wrap?TextWrapping.Wrap:TextWrapping.NoWrap,
                TextTrimming=TextTrimming.CharacterEllipsis,Margin=new Thickness(0,1,0,1)};
        }
        static Button Btn(string text, Action action,bool primary=false,bool soft=false) {
            var b=new Button{Content=text,Margin=new Thickness(3,2,3,2),VerticalAlignment=VerticalAlignment.Center};
            if(primary){b.Background=B(Blue);b.Foreground=B("#FFFFFF");}
            else if(soft){b.Background=B("#F5F7FB");b.Foreground=B(Muted);}
            b.Click+=(s,e)=>action();
            return b;
        }
        static StackPanel Stack(params UIElement[] children) {
            var box=new StackPanel();
            foreach(var el in children) if(el!=null)box.Children.Add(el);
            return box;
        }
        static StackPanel Row(params UIElement[] children) {
            var box=Stack(children);box.Orientation=Orientation.Horizontal;box.VerticalAlignment=VerticalAlignment.Center;return box;
        }
        static Border Panel(UIElement child,string bg="#FFFFFF",int pad=12,int radius=12) {
            return new Border{Child=child,Background=B(bg),CornerRadius=new CornerRadius(radius),Padding=new Thickness(pad)};
        }
        static Grid Cols(double[] widths,params UIElement[] children) {
            var g=new Grid();
            foreach(double w in widths)g.ColumnDefinitions.Add(new ColumnDefinition{Width=w==0?GridLength.Auto:
                w<0?new GridLength(-w,GridUnitType.Star):new GridLength(w)});
            for(int i=0;i<children.Length;i++) if(children[i]!=null){Grid.SetColumn(children[i],i);g.Children.Add(children[i]);}
            return g;
        }
        static void Add(DockPanel p,UIElement el,Dock dock=Dock.Top) {DockPanel.SetDock(el,dock);p.Children.Add(el);}
        static Border Gap(UIElement body,int margin=9) {
            return new Border {Child=body,Margin=new Thickness(0,0,0,margin)};
        }
        TextBlock status;
        Button refresh,selected;
        Border cards,speed,entries;
        ScrollViewer scroll;
        TextBox search;
        Canvas chart;
        void Build() {
            var root=new DockPanel{Margin=new Thickness(Narrow?10:18,11,Narrow?10:18,8)};
            var logo=Panel(T("V",19,"#FFFFFF",true),Blue,0,9);
            logo.Width=34;logo.Height=34;logo.HorizontalAlignment=HorizontalAlignment.Left;
            ((TextBlock)logo.Child).TextAlignment=TextAlignment.Center;
            var brand=Cols(new double[]{43,-1},logo,T("ViaGlance",21,Ink,true));
            var tabs=Row(Btn(L("Live","实时访问"),()=>Go(0),page==0,page!=0),
                Btn(L("Route Check","线路自检"),()=>Go(1),page==1,page!=1),
                Btn(L("Settings","设置"),()=>Go(2),page==2,page!=2));
            tabs.HorizontalAlignment=HorizontalAlignment.Center;
            var eye=Btn(prefs.Hide?L("Show IP","显示 IP"):L("Hide IP","隐藏 IP"),HideIPs,false,true);
            eye.ToolTip="Ctrl + Shift + H";
            refresh=Btn(L("↻  Refresh","↻  刷新全部"),()=>Run(null));
            var right=Row(eye,refresh);
            var top=Narrow?Stack(Cols(new double[]{-1,0},brand,right),tabs): (UIElement)Cols(new double[]{-1,0,-1},brand,tabs,right);
            right.HorizontalAlignment=HorizontalAlignment.Right;
            Add(root,Gap(top,12));
            status=T("",12,Muted,false,true);status.Margin=new Thickness(2,8,2,2);
            Add(root,status,Dock.Bottom);
            cards=new Border();speed=new Border();entries=new Border{VerticalAlignment=VerticalAlignment.Top};
            scroll=new ScrollViewer{VerticalScrollBarVisibility=ScrollBarVisibility.Auto,HorizontalScrollBarVisibility=ScrollBarVisibility.Disabled};
            selected=null;search=null;
            if(page==2) {
                scroll.Content=Settings();
                root.Children.Add(scroll);
            } else {
                var list=Stack();
                if(page==0) {
                    search=new TextBox{Text=query,MaxLength=180,MinWidth=80,Margin=new Thickness(4,2,1,2)};
                    search.TextChanged+=(s,e)=>{query=search.Text;RenderList();scroll.ScrollToTop();};
                    var filters=Row();
                    for(int i=0;i<3;i++) {
                        int f=i;
                        var b=Btn(new[]{L("All","全部"),L("Direct","直连"),L("Proxy","代理")}[i],()=>{filter=f;Build();},filter==i,filter!=i);
                        b.Padding=new Thickness(10,5,10,5);filters.Children.Add(b);
                    }
                    var lookup=Cols(new double[]{0,-1},T(L("Search ","搜索 "),12,Muted),search);
                    list.Children.Add(Gap(Narrow?Cols(new double[]{0,-1},filters,lookup):
                        Cols(new double[]{-1,0,246},T(L("Recent activity","最近访问"),19,Ink,true),filters,lookup),7));
                } else {
                    selected=Btn("",()=>Run(Service.All.Where(s=>chosen.Contains(s.Host)).ToArray()),true);
                    var pick=Btn(L("Select pins","选择已关注"),()=>{chosen.Clear();foreach(var s in Service.All.Where(s=>prefs.Pins.Contains(s.Host)))chosen.Add(s.Host);RenderList();});
                    var all=Btn(L("All / none","全选或取消"),()=>{if(chosen.Count==Service.All.Count)chosen.Clear();else foreach(var s in Service.All)chosen.Add(s.Host);RenderList();});
                    var opts=Row(pick,all);
                    list.Children.Add(Gap(Cols(new double[]{-1,0},Narrow?(UIElement)opts:Cols(new double[]{-1,0},T(L("Route Check","线路自检"),19,Ink,true),opts),selected)));
                    list.Children.Add(Gap(T(L("Test a single service or a selection. No sign-in or browser cookies.","点单行检测或勾选多个服务。仅建立加密连接，不登录账号。"),12,Muted,false,true)));
                }
                if(!Narrow) list.Children.Add(Headings());
                if(Narrow || shortWindow) {
                    scroll.Content=Stack(Gap(cards),page==0?Gap(speed):null,list,entries);
                    root.Children.Add(scroll);
                } else {
                    Add(root,Gap(cards));if(page==0) Add(root,Gap(speed));Add(root,list);
                    scroll.Content=entries; root.Children.Add(scroll);
                }
            }
            Content=new Border { Background=Background, Child=root };Update();
        }

        UIElement Card(string title,string main,string caption,string bg,string accent) {
            var value=T(main,Narrow?16:20,Ink,true);
            value.ToolTip=main;value.FontFamily=new FontFamily("Cascadia Mono, Consolas, Microsoft YaHei UI");
            var note=T(caption,12,Muted);note.ToolTip=caption;
            var box=Narrow ? Cols(new double[]{-1,-1.3},Stack(T(title,13,accent,true),note),value) :
                (UIElement)Stack(T(title,13,accent,true),value,note);
            var card=Panel(box,bg,Narrow?7:13);
            card.Margin=Narrow?new Thickness(0,2,0,2):new Thickness(3,0,3,0);
            return card;
        }
        string Explain(Pair pair,bool global) {
            if(pair.Conflict) return L("Checks disagree","两站结果不同");
            if(global && pair.Wrong(prefs.Expected))return L("Unexpected IP","地址异常");
            if(!pair.Confirmed) return L("Unverified","待核对");
            var route=pair.A.Route?.Label(prefs)??L("System","系统网络");
            if(global && pair.Matches(prefs.Expected))route=L("IP match","地址匹配");
            return route+(!prefs.Hide && pair.Place!="" ? " · "+pair.Place:"");
        }
        void Cards() {
            var c=sample.Config;
            var relay=!c.Connected?(client.Configured?L("Disconnected","连接中断"):L("Basic mode","基础模式")):
                c.Mode=="direct"?L("Direct","全局直连"):c.Mode=="rule" && !c.Fixed?L("By rule","按规则分流"):Setup.DisplayNode(c.Relay,prefs);
            string policy=c.Policy=="urltest"?L("Auto","自动选优"):c.Policy=="fallback"?L("Fallback","故障切换"):
                c.Policy=="loadbalance"?L("Balanced","负载均衡"):c.Mode=="rule" && !c.Fixed?L("Rule","规则模式"):L("Manual","手动选择");
            string network=prefs.Hide?"":sample.Interface;
            var a=Card(L("CURRENT RELAY","当前中转"),relay,c.Connected?policy+"  "+network:network,Lilac,Purple);
            var b=Card(L("CHINA CHECK","国内检测"),prefs.Mask(exits.China.IP),Explain(exits.China,false),Mint,Green);
            bool alert=exits.Global.Conflict || exits.Global.Wrong(prefs.Expected);
            var d=Card(L("GLOBAL EXIT","海外出口"),prefs.Mask(exits.Global.IP),Explain(exits.Global,true),alert?"#FFE9ED":Sky,alert?Red:Blue);
            cards.Child=Narrow?Stack(a,b,d):(UIElement)Cols(new double[]{-1,-1,-1},a,b,d);
        }
        void Speed() {
            if(page!=0)return;
            var latest=rates.LastOrDefault()??new double[]{0,0};
            var meter=Stack(T((Narrow?"↓  ":L("↓ Down   ","↓ 下载   "))+Volume(latest[0])+"/s",14,Blue,true),T((Narrow?"↑  ":L("↑ Up       ","↑ 上传   "))+Volume(latest[1])+"/s",14,Green,true));
            meter.VerticalAlignment=VerticalAlignment.Center;
            var latency=Stack(T(L("China  ","国内  ")+exits.China.Delay,12,Muted),T(L("Global  ","海外  ")+exits.Global.Delay,12,Muted));
            latency.VerticalAlignment=VerticalAlignment.Center;
            chart=new Canvas {Height=54,ClipToBounds=true,Background=B("#FBFDFF")};
            chart.SizeChanged+=(s,e)=>{if(ReferenceEquals(s,chart))Plot();};
            chart.ToolTip=L("Last 60 seconds · Download / Upload · HTTPS response time","最近 60 秒 · 下载和上传 · HTTPS 响应耗时");
            var graph=Cols(new double[]{Narrow?120:177,-1,Narrow?108:141},meter,chart,latency);
            latency.Margin=new Thickness(12,0,0,0);
            speed.Child=Panel(graph,"#FFFFFF",10);
        }
        void Plot() {
            chart.Children.Clear();
            var w=chart.ActualWidth;
            if(w<=0)return;
            for(int i=0;i<3;i++)chart.Children.Add(new System.Windows.Shapes.Line{X1=0,X2=w,Y1=5+i*22,Y2=5+i*22,Stroke=B(Line),StrokeDashArray=new DoubleCollection{3,4}});
            if(rates.Count<2)return;
            var peak=Math.Max(1024,rates.Max(r=>Math.Max(r[0],r[1])))*1.08;
            for(int n=0;n<2;n++) {
                var line=new Polyline{Stroke=B(n==0?Blue:Green),StrokeThickness=1.8,StrokeLineJoin=System.Windows.Media.PenLineJoin.Round};
                foreach(var samplePoint in rates)line.Points.Add(new Point(w*(1-(rates.Last()[2]-samplePoint[2])/TimeSpan.TicksPerSecond/60),51-48*samplePoint[n]/peak));
                chart.Children.Add(line);
            }
        }
        void Status() {
            refresh.IsEnabled=hasSample && !Paused && !busy;
            if(selected!=null) {
                selected.Content=busy?L("Checking…","检测中…"):L("Check selected","检测所选")+"  "+chosen.Count;
                selected.IsEnabled=!busy && chosen.Count>0 && sample.Config.Connected && !Paused;
            }
            bool wrong=exits.Global.Wrong(prefs.Expected);
            status.Foreground=B(wrong || Paused || settingsError ? Red:Muted);
            string title=settingsError ? L("Could not save preferences.","未能保存设置。"):
                Paused ? L("Checks paused. Review your local controller and fixed profile in Settings.","检测暂停。请检查设置中的本机控制器和固定线路配置。"):
                wrong ? L("Global IP does not match your reference.","海外出口和对照地址不符。"):
                busy ? L("Checking public IPs and routes…","正在核对公网出口和线路…"):
                page==2 ? L("Preferences stay on this PC. The controller key is kept in memory only.","偏好设置保存在本机，控制器密钥仅在本次运行期间保留。"):
                exits.Time!=default(DateTime) && (!exits.China.Confirmed || !exits.Global.Confirmed) ? L("Some checks are inconclusive. Refresh to retry.","部分检测未能确认。请点击刷新重试。"):
                !sample.Config.Connected ? L("Basic mode · Refresh checks system IPs. For per-site routes, connect a local controller in Settings.","基础模式 · 刷新可查询系统公网出口，逐站分流需在设置中连接本机控制器。"):
                L("Routes are observed. Per-site IPs are estimated from matching checks.","线路来自实际连接，网站出口 IP 按同线路的检测结果推断。");
            status.Text=title+(exits.Time==default(DateTime)?"":"  ·  "+exits.Time.ToString("HH:mm:ss"));
        }
    }
}
