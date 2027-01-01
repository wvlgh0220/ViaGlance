using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;

namespace ViaGlance {
    internal partial class Dashboard {
        double[] Columns => new double[]{page==1?65:36,-1,115,103,161,78};
        Border Headings() {
            var h=Cols(Columns,null,T(L("Site or service","网站或服务"),12,Muted,true),
                T(page==1?L("Result","检测结果"):L("App","应用"),12,Muted,true),T(L("Route","线路"),12,Muted,true),
                T(L("Estimated IP","推断出口 IP"),12,Muted,true),T(L("Test","检测"),12,Muted,true));
            return Panel(h,"#E8EEF7",9,7);
        }
        Button Star(string host) {
            bool on=prefs.Pins.Contains(host);
            var star=Btn(on?"★":"☆",()=>Pin(host));
            star.FontSize=18;star.Padding=new Thickness(3);star.Background=B("#00FFFFFF");star.Foreground=B(on?"#CC7903":Muted);
            star.ToolTip=on?L("Unpin","取消关注"):L("Pin to top","关注置顶");
            star.IsEnabled=Service.ValidPin(host);
            return star;
        }
        int Rank(string host) {int x=prefs.Pins.IndexOf(host);return x<0?Int32.MaxValue:x;}
        void RenderList() {
            if(page==2){if(pinsBox!=null)Pins();return;}


            var list=Stack();
            if(page==1) {
                foreach(var site in Service.All.OrderBy(s=>Rank(s.Host)))list.Children.Add(Item(site.Host,site,null));
            } else {
                var visits=history.Groups();
                var live=visits.Select(v=>v.Pin).ToList();
                if(filter==0) foreach(var pin in prefs.Pins.Where(h=>!live.Contains(h)))visits.Add(new Visit{Host=pin,Service=Service.Find(pin)});
                foreach(var v in visits.OrderBy(v=>Rank(v.Pin))) {
                    if(filter==1 && v.Route?.Kind!=PathType.Direct)continue;
                    if(filter==2 && v.Route?.Kind!=PathType.Proxy && v.Route?.Kind!=PathType.Fixed)continue;
                    if(!Service.Match(query,v.Host,v.App,v.Pin) && !(v.Service?.Search(query)??false))continue;
                    list.Children.Add(Item(v.Pin,v.Service,v));
                    if(list.Children.Count>=120)break;
                }
                if(list.Children.Count==0) {
                    var empty=Stack(T(!sample.Config.Connected?L("Basic mode","基础模式"):L("No recent activity","暂无匹配的访问"),17,Ink,true),
                        T(!sample.Config.Connected?L("Use Refresh to check your public IPs. Connect Clash in Settings to view individual sites.","点击刷新查询公网出口。在设置中接入 Clash 后可查看各个网站。"):
                            L("Open a site or change your search. Click a star to keep it at the top.","打开网页或更改搜索条件。点击星标即可置顶。"),13,Muted,false,true));
                    list.Children.Add(Panel(empty,"#FFFFFF",23));
                }
            }
            entries.Child=list;Status();
        }

        UIElement Item(string host,Service site,Visit activity) {
            bool pin=prefs.Pins.Contains(host);
            bool check=page==1;
            Check result=null;
            if(check) results.TryGetValue(host,out result);
            var route=check?result?.Route:activity?.Route;
            string label=site?.Name(prefs)??activity?.Name(prefs)??host;
            string actual=activity?.Host??host;
            var name=Stack(T(label,14,Ink,true),Preferences.IP(actual)==""?T(actual,12,Muted):null);
            name.VerticalAlignment=VerticalAlignment.Center;
            var test=site!=null && (check || pin)?Btn(!results.ContainsKey(host)?L("Check","检测"):L("Retest","复测"),()=>{
                if(!check) Go(1);
                Run(new[]{site});
            }):null;
            if(test!=null) {
                test.Padding=new Thickness(6,5,6,5);
                test.IsEnabled=sample.Config.Connected && !busy && !Paused;
                test.ToolTip=site.Host;
            }
            string ip=check?result?.IP:exits.Estimate(route);
            string key=host+"|"+activity?.App+"|"+route?.Key;
            string source=check?result?.Label(prefs)??L("Not checked","未检测"):
                route==null?L("No activity","暂无活动"):String.IsNullOrEmpty(activity?.App)?L("Unknown","未知应用"):activity.App;
            string tint=check && result!=null?(result.Severity==2?Red:result.Severity==1?Amber:Green):Muted;
            var secondary=Stack(T(source,12,tint,check),check && result!=null?T(result.Time.ToString("HH:mm:ss"),11,Muted):null);
            secondary.VerticalAlignment=VerticalAlignment.Center;
            var start=Row(Star(host));
            if(check) {
                var box=new CheckBox{IsChecked=chosen.Contains(host),VerticalAlignment=VerticalAlignment.Center,ToolTip=label,Margin=new Thickness(0,0,1,0)};
                box.Click+=(s,e)=>{if(box.IsChecked==true)chosen.Add(host);else chosen.Remove(host);Status();};
                start.Children.Insert(0,box);
            }
            string routeColor=route?.Kind==PathType.Direct?Green:route==null?Muted:route.Allowed?Blue:Amber;
            var badge=Panel(T(route?.Label(prefs)??"—",12,routeColor,true),routeColor==Green?Mint:Sky,5,6);
            badge.HorizontalAlignment=HorizontalAlignment.Left;badge.VerticalAlignment=VerticalAlignment.Center;
            var address=T(prefs.Mask(ip),14,Ink,true);
            address.FontFamily=new System.Windows.Media.FontFamily("Consolas");
            address.ToolTip=address.Text;
            var line=Narrow?Stack(Cols(new double[]{0,-1,0,0},start,name,badge,test),
                Cols(new double[]{-1,160},secondary,address)):(UIElement)Cols(Columns,start,name,secondary,badge,address,test);
            var wrap=Stack(line);
            if(route!=null) {
                name.Cursor=Cursors.Hand;
                name.Background=B("#00FFFFFF");
                name.ToolTip=L("Show details","查看详情");
                name.MouseLeftButtonUp+=(s,e)=>{openKey=openKey==key?"":key;RenderList();};
                if(openKey==key) {
                    string note=route.Label(prefs)+"  ·  "+Setup.DisplayNode(route.Node,prefs);
                    if(activity!=null) {
                        note+="  ·  ↓ "+Volume(activity.Down)+"  ↑ "+Volume(activity.Up)+"  ·  "+activity.Last.ToLocalTime().ToString("HH:mm:ss");
                        note+="\n"+String.Join("  ·  ",activity.Hosts.Take(12).Select(h=>Preferences.IP(h)!=""?prefs.Mask(h):h));
                    }
                    wrap.Children.Add(Panel(T(note,12,Muted,false,true),Sky,8,6));
                }
            }
            return Gap(Panel(wrap,pin?"#FFF9EA":"#FFFFFF",9,8),3);
        }
        StackPanel pinsBox;
        TextBox pinSearch;
        void Pins() {
            pinsBox.Children.Clear();
            string q=pinSearch.Text.Trim().ToLowerInvariant();
            var all=prefs.Pins.Concat(Service.All.Select(s=>s.Host)).Distinct().ToList();
            if(Service.ValidPin(q) && Service.Find(q)==null && !all.Contains(q))all.Insert(0,q);
            foreach(string host in all) {
                var service=Service.Find(host);
                if(!Service.Match(q,host) && !(service?.Search(q)??false))continue;
                var name=T(service?.Name(prefs)??host,13,Ink,true);
                var controls=Row();
                if(prefs.Pins.Contains(host)) {
                    controls.Children.Add(Btn("↑",()=>Move(host,-1)));
                    controls.Children.Add(Btn("↓",()=>Move(host,1)));
                }
                pinsBox.Children.Add(Cols(new double[]{38,-1,0},Star(host),name,controls));
            }
        }
        static ComboBox Pick(string[] options,int index,Action<int> changed) {
            var c=new ComboBox{ItemsSource=options,SelectedIndex=index,Padding=new Thickness(8,5,8,5),MinWidth=144,VerticalAlignment=VerticalAlignment.Center};
            c.SelectionChanged+=(s,e)=>{if(c.SelectedIndex>=0)changed(c.SelectedIndex);};
            return c;
        }
        static CheckBox Toggle(string caption,bool state,Action<bool> change) {
            var b=new CheckBox {Content=T(caption,13,Ink,false,true),IsChecked=state};
            b.Click+=(s,e)=>change(b.IsChecked==true);
            return b;
        }
        UIElement Section(string title,params UIElement[] children) {
            var body=Stack(Gap(T(title,16,Ink,true)));
            foreach(var e in children)body.Children.Add(Gap(e,5));
            return Gap(Panel(body,"#FFFFFF",16));
        }
        TextBlock Hint(string en,string zh) => T(L(en,zh),12,Muted,false,true);
        UIElement Settings() {
            var langs=new[]{"system","en","zh"};
            var locale=Pick(new[]{L("System","跟随系统"),"English","简体中文"},Array.IndexOf(langs,prefs.Language),i=>{
                prefs.Language=langs[i];Save();Build();
            });
            var display=Section(L("Language & display","语言与显示"),
                Cols(new double[]{-1,0},T("Language  /  语言"),locale),
                Toggle(L("Hide the entire IP when masking","隐藏 IP 时全部遮挡"),prefs.Full,b=>{prefs.Full=b;Save();}),
                Hint("Ctrl+Shift+H masks the middle two IPv4 sections by default. Domain and app names remain visible.",
                    "Ctrl+Shift+H 默认遮挡 IPv4 中间两段。应用名和域名仍然可见。"));
            var port=new TextBox{Text=prefs.Controller==0?"":prefs.Controller.ToString(),MaxLength=5};
            var key=new PasswordBox{MaxLength=256,Padding=new Thickness(8,5,8,5)};
            var error=T("",12,Red);error.Visibility=Visibility.Collapsed;
            var connection=Section(L("Local Clash controller","本机 Clash 控制器"),
                Hint("Optional. Use the HTTP controller port from your own client, not the mixed proxy port. The host is fixed to 127.0.0.1.",
                     "可选。填写客户端的外部控制器 HTTP 端口，与混合代理端口不同。仅连接本机 127.0.0.1。"),
                Cols(new double[]{145,-1},T(L("Controller port","控制器端口")),port),
                Cols(new double[]{145,-1},T(L("Session key","本次密钥")),key),
                Hint("The key stays in memory. Enter it again after restarting if your controller requires it.",
                     "密钥仅在本次运行时保留。如果控制器需要密钥，重启后请重新输入。"),
                Row(Btn(L("Connect","连接"),()=>{
                    int n;
                    if(!Int32.TryParse(port.Text,out n) || n<1 || n>65535) {error.Visibility=Visibility.Visible;error.Text=L("Enter a valid port.","请输入有效端口。");return;}
                    ChangeController(n,key.Password);
                },true),Btn(L("Use basic mode","使用基础模式"),()=>ChangeController(0,""),false,true)),error,
                Toggle(L("Only check with the fixed 209 profile","仅在固定 209 配置生效时检测"),prefs.RequireProfile,b=>{
                    prefs.RequireProfile=b;Save();InvalidateData();Status();
                }),Hint("For a special profile only. This limits ViaGlance probes. It does not control other apps.",
                    "仅适用于专用配置。此开关只限制本工具的检测请求，不控制其他应用。"));
            var reference=new PasswordBox{MaxLength=60,Padding=new Thickness(8,5,8,5)};
            var note=T(prefs.Expected==""?L("No reference saved","尚未设置"):L("Reference saved","已保存对照地址"),12,Muted);
            Action<string> saveIP=ip=>{prefs.Expected=ip==""?"":Preferences.Digest(ip);Save();InvalidateData();Build();};
            var expected=Section(L("Verify the global IP","核对海外出口"),
                Hint("Enter the complete expected IP. Only a comparison digest stays on this PC.","输入你信任的完整公网 IP。只在本机保存对照指纹。"),
                reference,Row(Btn(L("Save IP","保存对照地址"),()=>{
                    var ip=Preferences.IP(reference.Password);
                    if(ip==""){note.Text=L("Invalid IP","请输入正确的 IP");return;}
                    saveIP(ip);
                }),Btn(L("Remove","取消对照"),()=>saveIP(""),false,true)),note);
            int[] delays={0,30,60,180},retention={1,3,5,10};
            var refreshSettings=Section(L("Refresh & privacy","刷新与隐私"),
                Cols(new double[]{-1,0},T(L("Automatic checks with Clash","连接 Clash 后定时检测")),Pick(new[]{L("Off","关闭"),"30 s","1 min","3 min"},Array.IndexOf(delays,prefs.Seconds),i=>{prefs.Seconds=delays[i];Save();})),
                Cols(new double[]{-1,0},T(L("Keep recent activity","记录保留")),Pick(retention.Select(n=>n+" min").ToArray(),Array.IndexOf(retention,prefs.Minutes),i=>{prefs.Minutes=retention[i];Save();})),
                Toggle(L("Skip the extra city lookup","不额外查询海外城市"),prefs.SkipGeo,b=>{prefs.SkipGeo=b;Save();}),
                Hint("IP checks use ipip.net, 3322.net, ipify.org and Cloudflare. Optional city lookup uses ipwho.is.",
                    "出口核对使用 ipip.net、3322.net、ipify.org 和 Cloudflare。可选城市查询使用 ipwho.is。"));
            pinsBox=Stack();pinSearch=new TextBox{MaxLength=253};pinSearch.TextChanged+=(s,e)=>Pins();Pins();
            var pins=Section(L("Pinned services","关注网站"),Hint("Search or enter a domain. Stars pin services. Custom domains support observation only.",
                "搜索服务或输入域名。点击星标置顶。自定义域名只用于观察流量。"),pinSearch,pinsBox);
            return Stack(display,connection,expected,refreshSettings,pins);
        }
    }
}
