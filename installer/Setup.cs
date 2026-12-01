// KPI Schedule: small custom installer (WPF on the .NET Framework 4.8 that ships with Windows).
// Downloads the latest GitHub release, asks before updating, installs per user without admin rights.
// The same exe is copied to the app folder as uninstall.exe and runs in uninstall mode with --uninstall.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shell;
using Microsoft.Win32;

[assembly: AssemblyTitle("KPI Schedule Setup")]
[assembly: AssemblyVersion("1.0.0.0")]

namespace KpiSetup
{
    class Release
    {
        public string Tag, Version, Url, Body;
        public long Size;
    }

    static class Program
    {
        [STAThread]
        static void Main(string[] args)
        {
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072; // TLS 1.2
            bool un = false;
            foreach (string a in args) if (a == "--uninstall") un = true;

            // Uninstall started from the installed copy: re-run from TEMP so the app folder can be deleted.
            string self = Assembly.GetExecutingAssembly().Location;
            if (un && Setup.IsInsideInstallDir(self))
            {
                string tmp = Path.Combine(Path.GetTempPath(), "kpi-schedule-uninstall.exe");
                try { File.Copy(self, tmp, true); Process.Start(tmp, "--uninstall"); return; } catch { }
            }
            var app = new Application();
            app.Run(new Setup(un));
        }
    }

    class Setup : Window
    {
        const string Repo = "matematik1/kpi-schedule";
        const string AppExe = "kpi_schedule.exe";
        const string AppName = "KPI Schedule";
        const string RegKey = @"Software\KpiSchedule";
        const string UninstKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\KpiSchedule";
        const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";

        bool uk = true, dark, uninstallMode, accepted, optDesktop = true, optAuto, optLaunch = true, optKeep = true, busy, installedExists, freshInstall = true;
        string page = "check";
        string installDir = DefaultDir();
        string installedVer = "";
        string errorText = "";
        Release rel;
        int pct;

        // progress page parts
        ProgressBar bar;
        TextBlock pctText, stageText;
        List<Border> stageDots = new List<Border>();
        List<TextBlock> stageLabels = new List<TextBlock>();
        List<System.Windows.Shapes.Path> stageTicks = new List<System.Windows.Shapes.Path>();
        string[] stageNames;
        int[] stageStart;

        // palette
        Brush cBg, cCard, cText, cSub, cLine, cAcc, cAccText, cField, cPage;

        public static string DefaultDir()
        {
            return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", AppName);
        }
        public static bool IsInsideInstallDir(string path)
        {
            using (var k = Registry.CurrentUser.OpenSubKey(RegKey))
            {
                string d = k == null ? null : k.GetValue("InstallDir") as string;
                return d != null && path.StartsWith(d, StringComparison.OrdinalIgnoreCase);
            }
        }

        string T(string a, string b) { return uk ? a : b; }
        static Brush B(string hex) { var c = (Color)ColorConverter.ConvertFromString(hex); var b = new SolidColorBrush(c); b.Freeze(); return b; }

        public Setup(bool uninstall)
        {
            uninstallMode = uninstall;
            Width = 760; Height = 560;
            ResizeMode = ResizeMode.CanMinimize;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Title = "KPI Schedule Setup";
            FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI");
            UseLayoutRounding = true;
            SnapsToDevicePixels = true;
            WindowChrome.SetWindowChrome(this, new WindowChrome
            {
                CaptionHeight = 40, ResizeBorderThickness = new Thickness(0), GlassFrameThickness = new Thickness(0, 0, 0, 1),
                UseAeroCaptionButtons = false, CornerRadius = new CornerRadius(0)
            });
            try
            {
                var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize");
                if (k != null) dark = Convert.ToInt32(k.GetValue("AppsUseLightTheme", 1)) == 0;
            } catch { }

            using (var k = Registry.CurrentUser.OpenSubKey(RegKey))
            {
                if (k != null)
                {
                    installedVer = (k.GetValue("Version") as string) ?? "";
                    string d = k.GetValue("InstallDir") as string;
                    if (!string.IsNullOrEmpty(d) && File.Exists(Path.Combine(d, AppExe))) { installDir = d; installedExists = true; freshInstall = false; }
                }
            }
            Loaded += delegate
            {
                if (uninstallMode) { page = "remove"; Render(); }
                else StartCheck();
            };
            Closing += delegate(object s, System.ComponentModel.CancelEventArgs e) { if (busy) e.Cancel = true; };
            Render();
        }

        // ---------- palette and styles ----------
        void ApplyTheme()
        {
            if (dark)
            {
                cPage = B("#202229"); cBg = B("#202229"); cCard = B("#2A2D36"); cText = B("#F2F3F7"); cSub = B("#B0B5C2");
                cLine = B("#3C404C"); cAcc = B("#8FAAF2"); cAccText = B("#0B1226"); cField = B("#171920");
            }
            else
            {
                cPage = B("#F3F4F8"); cBg = B("#F3F4F8"); cCard = B("#FFFFFF"); cText = B("#1A1B21"); cSub = B("#575C6B");
                cLine = B("#D2D5E0"); cAcc = B("#3E5BA9"); cAccText = B("#FFFFFF"); cField = B("#FFFFFF");
            }
            string sub = dark ? "#B0B5C2" : "#575C6B", acc = dark ? "#8FAAF2" : "#3E5BA9", accText = dark ? "#0B1226" : "#FFFFFF", text = dark ? "#F2F3F7" : "#1A1B21", line = dark ? "#3C404C" : "#D2D5E0";
            string xaml =
            "<ResourceDictionary xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'>" +
            "<Style x:Key='Btn' TargetType='Button'><Setter Property='Cursor' Value='Hand'/><Setter Property='FontSize' Value='14'/><Setter Property='Template'><Setter.Value>" +
            "<ControlTemplate TargetType='Button'><Border x:Name='b' Background='{TemplateBinding Background}' BorderBrush='{TemplateBinding BorderBrush}' BorderThickness='1' CornerRadius='4' Padding='{TemplateBinding Padding}'>" +
            "<ContentPresenter HorizontalAlignment='Center' VerticalAlignment='Center'/></Border><ControlTemplate.Triggers>" +
            "<Trigger Property='IsMouseOver' Value='True'><Setter TargetName='b' Property='Opacity' Value='0.86'/></Trigger>" +
            "<Trigger Property='IsEnabled' Value='False'><Setter TargetName='b' Property='Opacity' Value='0.4'/></Trigger>" +
            "<Trigger Property='IsKeyboardFocused' Value='True'><Setter TargetName='b' Property='BorderBrush' Value='" + acc + "'/></Trigger>" +
            "</ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>" +
            "<Style x:Key='Chk' TargetType='CheckBox'><Setter Property='Cursor' Value='Hand'/><Setter Property='Template'><Setter.Value>" +
            "<ControlTemplate TargetType='CheckBox'><StackPanel Orientation='Horizontal' Background='Transparent'>" +
            "<Border x:Name='box' Width='20' Height='20' CornerRadius='4' BorderThickness='1.5' BorderBrush='" + sub + "' Background='Transparent' VerticalAlignment='Center'>" +
            "<Path x:Name='tick' Data='M4,9.5 L8,13.5 L15,5.5' Stroke='" + accText + "' StrokeThickness='2' Visibility='Collapsed' Stretch='None'/></Border>" +
            "<ContentPresenter Margin='12,0,0,0' VerticalAlignment='Center'/></StackPanel><ControlTemplate.Triggers>" +
            "<Trigger Property='IsChecked' Value='True'><Setter TargetName='box' Property='Background' Value='" + acc + "'/><Setter TargetName='box' Property='BorderBrush' Value='" + acc + "'/><Setter TargetName='tick' Property='Visibility' Value='Visible'/></Trigger>" +
            "<Trigger Property='IsKeyboardFocused' Value='True'><Setter TargetName='box' Property='BorderBrush' Value='" + text + "'/></Trigger>" +
            "</ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>" +
            "<Style x:Key='Bar' TargetType='ProgressBar'><Setter Property='Height' Value='6'/><Setter Property='Template'><Setter.Value>" +
            "<ControlTemplate TargetType='ProgressBar'><Grid><Border CornerRadius='3' Background='" + line + "'/><Border x:Name='PART_Track'/>" +
            "<Border x:Name='PART_Indicator' CornerRadius='3' Background='" + acc + "' HorizontalAlignment='Left'/></Grid></ControlTemplate></Setter.Value></Setter></Style>" +
            "</ResourceDictionary>";
            Resources = (ResourceDictionary)XamlReader.Parse(xaml);
        }

        // ---------- small UI helpers ----------
        TextBlock Tb(string text, double size, Brush fg, FontWeight? weight = null, double top = 0, double bottom = 0)
        {
            return new TextBlock
            {
                Text = text, FontSize = size, Foreground = fg, TextWrapping = TextWrapping.Wrap,
                FontWeight = weight ?? FontWeights.Normal, Margin = new Thickness(0, top, 0, bottom)
            };
        }

        Button Btn(string label, bool primary, RoutedEventHandler click, bool enabled = true, double w = 104)
        {
            var b = new Button
            {
                Content = label, Style = (Style)Resources["Btn"], MinWidth = w, Height = 36, Padding = new Thickness(18, 0, 18, 0),
                Background = primary ? cAcc : cBg, Foreground = primary ? cAccText : cText,
                BorderBrush = primary ? cAcc : cLine, FontWeight = primary ? FontWeights.SemiBold : FontWeights.Normal,
                Margin = new Thickness(8, 0, 0, 0), IsEnabled = enabled
            };
            b.Click += click;
            return b;
        }

        CheckBox Chk(object content, bool val, RoutedEventHandler changed)
        {
            var c = new CheckBox { Content = content, IsChecked = val, Style = (Style)Resources["Chk"], Foreground = cText, MinHeight = 44, FontSize = 14 };
            c.Click += changed;
            return c;
        }

        FrameworkElement Logo(double size)
        {
            string acc = "#3E5BA9";
            var canvas = new Canvas { Width = 16, Height = 16 };
            Action<double, double, double, double, double, string> rect = (x, y, w, h, r, fill) =>
            {
                var rc = new System.Windows.Shapes.Rectangle { Width = w, Height = h, RadiusX = r, RadiusY = r, Fill = B(fill) };
                Canvas.SetLeft(rc, x); Canvas.SetTop(rc, y); canvas.Children.Add(rc);
            };
            rect(1.5, 3, 13, 11, 2.5, "#FFFFFF");
            rect(1.5, 3, 13, 3.6, 1.8, "#BFD0FF");
            rect(4, 8.6, 3, 2.2, 0.6, acc);
            rect(9, 8.6, 3, 2.2, 0.6, acc);
            return new Border
            {
                Width = size, Height = size, CornerRadius = new CornerRadius(size * 0.25), Background = B(acc),
                Child = new Viewbox { Width = size * 0.62, Height = size * 0.62, Child = canvas }
            };
        }

        new FrameworkElement Icon(string pathData, string stroke, double size, double thick)
        {
            return new System.Windows.Shapes.Path
            {
                Data = Geometry.Parse(pathData), Stroke = B(stroke), StrokeThickness = thick, Width = size, Height = size,
                Stretch = Stretch.Uniform, StrokeLineJoin = PenLineJoin.Round, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round
            };
        }

        FrameworkElement Round(string fill, string pathData, double size)
        {
            var g = new Border { Width = size, Height = size, CornerRadius = new CornerRadius(size / 2), Background = B(fill), HorizontalAlignment = HorizontalAlignment.Center };
            g.Child = new Grid { Children = { Icon(pathData, "#FFFFFF", size * 0.5, 1.9) } };
            return g;
        }

        // ---------- rendering ----------
        void Render()
        {
            ApplyTheme();
            Background = cBg;
            var root = new Grid { Background = cBg };
            root.RowDefinitions.Add(new RowDefinition { Height = new GridLength(40) });
            root.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            root.RowDefinitions.Add(new RowDefinition { Height = new GridLength(68) });

            root.Children.Add(BuildTitleBar());
            var body = BuildBody();
            body.Margin = new Thickness(40, 8, 40, 0);
            Grid.SetRow(body, 1);
            root.Children.Add(body);
            var footer = BuildFooter();
            Grid.SetRow(footer, 2);
            root.Children.Add(footer);
            Content = root;
        }

        UIElement BuildTitleBar()
        {
            var g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            g.ColumnDefinitions.Add(new ColumnDefinition());
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var ic = Logo(18); ic.Margin = new Thickness(14, 0, 10, 0); ic.VerticalAlignment = VerticalAlignment.Center;
            g.Children.Add(ic);
            var title = Tb(uninstallMode ? T("Видалення — Розклад КПІ", "Uninstall — KPI Schedule") : T("Встановлення — Розклад КПІ", "Setup — KPI Schedule"), 12, cText);
            title.VerticalAlignment = VerticalAlignment.Center; title.TextWrapping = TextWrapping.NoWrap;
            Grid.SetColumn(title, 1);
            g.Children.Add(title);

            var tools = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            Grid.SetColumn(tools, 2);
            Func<object, string, RoutedEventHandler, double, Button> small = (content, tip, h, w) =>
            {
                var b = new Button { Content = content, Style = (Style)Resources["Btn"], Height = 28, Width = w, Background = Brushes.Transparent, BorderBrush = cLine, Foreground = cText, FontSize = 12, Margin = new Thickness(0, 0, 8, 0), ToolTip = tip, IsEnabled = !busy };
                b.Click += h;
                WindowChrome.SetIsHitTestVisibleInChrome(b, true);
                return b;
            };
            tools.Children.Add(small(uk ? "EN" : "УК", T("English", "Українська"), delegate { uk = !uk; Render(); }, 40));
            tools.Children.Add(small(Icon("M13.5,9.6 A5.8,5.8 0 0 1 6.4,2.5 A5.8,5.8 0 1 0 13.5,9.6 Z", dark ? "#F2F3F7" : "#1A1B21", 14, 1.4), T("Тема", "Theme"), delegate { dark = !dark; Render(); }, 40));
            var min = new Button { Content = Icon("M0,0 L10,0", dark ? "#F2F3F7" : "#1A1B21", 10, 1), Style = (Style)Resources["Btn"], Width = 46, Height = 40, Background = Brushes.Transparent, BorderBrush = Brushes.Transparent, ToolTip = T("Згорнути", "Minimize") };
            min.Click += delegate { WindowState = WindowState.Minimized; };
            WindowChrome.SetIsHitTestVisibleInChrome(min, true);
            var close = new Button { Content = Icon("M0,0 L10,10 M10,0 L0,10", dark ? "#F2F3F7" : "#1A1B21", 10, 1), Style = (Style)Resources["Btn"], Width = 46, Height = 40, Background = Brushes.Transparent, BorderBrush = Brushes.Transparent, ToolTip = T("Закрити", "Close"), IsEnabled = !busy };
            close.Click += delegate { Close(); };
            WindowChrome.SetIsHitTestVisibleInChrome(close, true);
            tools.Children.Add(min); tools.Children.Add(close);
            g.Children.Add(tools);
            return g;
        }

        UIElement BuildFooter()
        {
            var outer = new Border { Background = cCard, BorderBrush = cLine, BorderThickness = new Thickness(0, 1, 0, 0) };
            var g = new Grid { Margin = new Thickness(40, 0, 40, 0) };
            g.ColumnDefinitions.Add(new ColumnDefinition());
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var left = Tb(AppName + " Setup 1.0", 12, cSub); left.VerticalAlignment = VerticalAlignment.Center;
            g.Children.Add(left);
            var right = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            Grid.SetColumn(right, 1);

            if (page == "license" || page == "options")
                right.Children.Add(Btn(T("Назад", "Back"), false, delegate { page = page == "license" ? "welcome" : "license"; Render(); }));
            if (page == "welcome" || page == "update" || page == "same" || page == "remove" || page == "offline" || page == "license" || page == "options" || page == "fail")
            {
                string cancel = page == "update" ? T("Пізніше", "Later") : T("Скасувати", "Cancel");
                right.Children.Add(Btn(cancel, false, delegate { Close(); }));
            }
            string label = null; bool enabled = true; RoutedEventHandler act = null;
            switch (page)
            {
                case "welcome": label = T("Далі", "Next"); act = delegate { page = "license"; Render(); }; break;
                case "license": label = T("Далі", "Next"); enabled = accepted; act = delegate { page = "options"; Render(); }; break;
                case "options": label = T("Встановити", "Install"); act = delegate { StartInstall(); }; break;
                case "update": label = T("Оновити", "Update"); act = delegate { StartInstall(); }; break;
                case "same": label = T("Перевстановити", "Reinstall"); act = delegate { StartInstall(); }; break;
                case "remove": label = T("Видалити", "Remove"); act = delegate { StartUninstall(); }; break;
                case "offline": label = T("Спробувати ще раз", "Try again"); act = delegate { if (uninstallMode) return; StartCheck(); }; break;
                case "fail": label = T("Спробувати ще раз", "Try again"); act = delegate { StartInstall(); }; break;
                case "done": label = T("Готово", "Finish"); act = delegate { Finish(); }; break;
            }
            if (label != null) right.Children.Add(Btn(label, true, act, enabled, 112));
            g.Children.Add(right);
            outer.Child = g;
            return outer;
        }

        FrameworkElement BuildBody()
        {
            switch (page)
            {
                case "check": return BodyCheck();
                case "welcome": return BodyWelcome();
                case "license": return BodyLicense();
                case "options": return BodyOptions();
                case "progress": return BodyProgress();
                case "done": return BodyDone();
                case "update": case "same": return BodyUpdate();
                case "remove": return BodyRemove();
                case "fail": return BodyMessage("#C4561E", "M2,6 A9,9 0 0 1 14,6 M4.3,8.6 A5.6,5.6 0 0 1 11.7,8.6 M8,12 L8,12.01 M2,2 L14,14", T("Не вдалося завершити", "Couldn't finish"), errorText);
                default: return BodyMessage("#C4561E", "M2,6 A9,9 0 0 1 14,6 M4.3,8.6 A5.6,5.6 0 0 1 11.7,8.6 M8,12 L8,12.01 M2,2 L14,14",
                    T("Не вдалося перевірити версію", "Couldn't check for updates"),
                    T("Немає зв'язку з GitHub. Перевірте інтернет і спробуйте ще раз. Якщо застосунок уже встановлено, він працюватиме без змін.", "GitHub can't be reached. Check your internet and try again. If the app is already installed, it keeps working as before."));
            }
        }

        FrameworkElement BodyMessage(string fill, string icon, string title, string text)
        {
            var sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center, MaxWidth = 460 };
            sp.Children.Add(Round(fill, icon, 64));
            var t = Tb(title, 22, cText, FontWeights.SemiBold, 16, 8); t.TextAlignment = TextAlignment.Center; sp.Children.Add(t);
            var d = Tb(text, 14, cSub); d.TextAlignment = TextAlignment.Center; d.LineHeight = 21; sp.Children.Add(d);
            return sp;
        }

        FrameworkElement BodyCheck()
        {
            var sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center };
            var logo = Logo(72); logo.HorizontalAlignment = HorizontalAlignment.Center; sp.Children.Add(logo);
            var t = Tb(T("Перевіряємо останню версію", "Checking for the latest version"), 15, cText, null, 18, 16); t.TextAlignment = TextAlignment.Center; sp.Children.Add(t);
            // sliding indicator
            var track = new Border { Width = 200, Height = 4, CornerRadius = new CornerRadius(2), Background = cLine, ClipToBounds = true, HorizontalAlignment = HorizontalAlignment.Center };
            var slide = new Border { Width = 70, Height = 4, CornerRadius = new CornerRadius(2), Background = cAcc, HorizontalAlignment = HorizontalAlignment.Left, RenderTransform = new TranslateTransform(-70, 0) };
            var anim = new DoubleAnimation(-70, 200, new Duration(TimeSpan.FromMilliseconds(1100))) { RepeatBehavior = RepeatBehavior.Forever };
            ((TranslateTransform)slide.RenderTransform).BeginAnimation(TranslateTransform.XProperty, anim);
            track.Child = slide; sp.Children.Add(track);
            var s = Tb("github.com/" + Repo, 12, cSub, null, 14); s.TextAlignment = TextAlignment.Center; sp.Children.Add(s);
            return sp;
        }

        FrameworkElement BodyWelcome()
        {
            var g = new Grid { VerticalAlignment = VerticalAlignment.Center };
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(210) });
            g.ColumnDefinitions.Add(new ColumnDefinition());
            var left = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            var logo = Logo(112); logo.HorizontalAlignment = HorizontalAlignment.Center; left.Children.Add(logo);
            var cap = Tb(T("Розклад, посилання на пари і сповіщення за київським часом", "Schedule, class links and notifications in Kyiv time"), 12, cSub, null, 14);
            cap.TextAlignment = TextAlignment.Center; cap.Margin = new Thickness(10, 14, 20, 0); left.Children.Add(cap);
            g.Children.Add(left);

            var right = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            Grid.SetColumn(right, 1);
            right.Children.Add(Tb(T("Встановлення Розкладу КПІ", "Install KPI Schedule"), 28, cText, FontWeights.SemiBold, 0, 12));
            right.Children.Add(Tb(T("Інсталятор завантажить останню версію з GitHub і поставить її у вашу папку користувача. Права адміністратора не потрібні.", "Setup downloads the latest version from GitHub and puts it in your user folder. No administrator rights needed."), 14, cSub, null, 0, 16));
            right.Children.Add(VersionCard());
            right.Children.Add(Tb(T("Далі ви побачите ліцензійну угоду.", "Next, you will review the license agreement."), 12, cSub, null, 14));
            g.Children.Add(right);
            return g;
        }

        UIElement VersionCard()
        {
            var card = new Border { Background = cCard, BorderBrush = cLine, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(8), Padding = new Thickness(14, 12, 14, 12) };
            var row = new DockPanel();
            var ok = Icon("M8,1.5 A6.5,6.5 0 1 1 7.99,1.5 M5,8.2 L7,10.2 L11,6", "#2E9E5B", 18, 1.6); ok.SetValue(DockPanel.DockProperty, Dock.Left);
            row.Children.Add((UIElement)ok);
            string mb = rel == null ? "" : (" · ≈ " + Math.Max(1, (int)Math.Round(rel.Size / 1048576.0)) + " " + T("МБ", "MB"));
            var l = Tb(T("Остання версія: ", "Latest version: ") + (rel == null ? "" : rel.Version), 13, cText); l.Margin = new Thickness(10, 0, 0, 0); l.VerticalAlignment = VerticalAlignment.Center;
            var r = Tb("GitHub Releases" + mb, 12, cSub); r.HorizontalAlignment = HorizontalAlignment.Right; r.VerticalAlignment = VerticalAlignment.Center; r.TextWrapping = TextWrapping.NoWrap;
            DockPanel.SetDock(r, Dock.Right);
            row.Children.Add(r); row.Children.Add(l);
            card.Child = row;
            return card;
        }

        static string LicenseText()
        {
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("LICENSE"))
            {
                if (s == null) return "MIT License";
                using (var rd = new StreamReader(s, Encoding.UTF8)) return rd.ReadToEnd();
            }
        }

        FrameworkElement BodyLicense()
        {
            var g = new Grid();
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition());
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            var head = new StackPanel { Margin = new Thickness(0, 4, 0, 12) };
            head.Children.Add(Tb(T("Ліцензійна угода", "License agreement"), 22, cText, FontWeights.SemiBold, 0, 4));
            head.Children.Add(Tb(T("Це вільне програмне забезпечення за ліцензією MIT. Щоб продовжити, прийміть умови.", "This is free software under the MIT license. Accept the terms to continue."), 13, cSub));
            g.Children.Add(head);
            var box = new Border { Background = cField, BorderBrush = cLine, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(8) };
            var sv = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Padding = new Thickness(16, 12, 16, 12), Focusable = true };
            sv.Content = Tb(LicenseText().Replace("\r", ""), 12.5, cText);
            ((TextBlock)sv.Content).LineHeight = 19;
            box.Child = sv;
            Grid.SetRow(box, 1); g.Children.Add(box);
            var chk = Chk(T("Приймаю умови ліцензійної угоди", "I accept the terms of the license agreement"), accepted, delegate(object s, RoutedEventArgs e) { accepted = ((CheckBox)s).IsChecked == true; Render(); });
            chk.Margin = new Thickness(0, 6, 0, 6);
            Grid.SetRow(chk, 2); g.Children.Add(chk);
            return g;
        }

        FrameworkElement BodyOptions()
        {
            var sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            sp.Children.Add(Tb(T("Параметри встановлення", "Installation options"), 22, cText, FontWeights.SemiBold, 0, 12));
            sp.Children.Add(Tb(T("Папка встановлення", "Install folder"), 13, cSub, null, 0, 6));
            var row = new DockPanel();
            var browse = Btn(T("Огляд…", "Browse…"), false, delegate
            {
                using (var d = new System.Windows.Forms.FolderBrowserDialog())
                {
                    d.Description = T("Оберіть папку, у якій буде створено «KPI Schedule»", "Choose the folder where \"KPI Schedule\" will be created");
                    if (d.ShowDialog() == System.Windows.Forms.DialogResult.OK) { installDir = Path.Combine(d.SelectedPath, AppName); Render(); }
                }
            }, true, 90);
            browse.Margin = new Thickness(8, 0, 0, 0);
            DockPanel.SetDock(browse, Dock.Right);
            row.Children.Add(browse);
            var path = new Border { Background = cField, BorderBrush = cLine, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(4), Height = 36, Padding = new Thickness(12, 0, 12, 0) };
            var pt = Tb(installDir, 13, cText); pt.TextWrapping = TextWrapping.NoWrap; pt.TextTrimming = TextTrimming.CharacterEllipsis; pt.VerticalAlignment = VerticalAlignment.Center;
            path.Child = pt;
            row.Children.Add(path);
            sp.Children.Add(row);
            sp.Children.Add(Tb(T("Папка належить вашому користувачу, тому запит адміністратора не з'явиться.", "The folder belongs to your user, so no administrator prompt will appear."), 12, cSub, null, 8, 14));

            var card = new Border { Background = cCard, BorderBrush = cLine, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(8), Padding = new Thickness(16, 2, 16, 2) };
            var list = new StackPanel();
            list.Children.Add(Chk(T("Створити ярлик на робочому столі", "Create a desktop shortcut"), optDesktop, delegate(object s, RoutedEventArgs e) { optDesktop = ((CheckBox)s).IsChecked == true; }));
            var autoPanel = new StackPanel();
            autoPanel.Children.Add(Tb(T("Запускати разом із Windows", "Launch with Windows"), 14, cText));
            autoPanel.Children.Add(Tb(T("Потрібно, щоб сповіщення приходили після перезавантаження. Типово вимкнено.", "Needed for notifications after a restart. Off by default."), 12, cSub, null, 2));
            list.Children.Add(Chk(autoPanel, optAuto, delegate(object s, RoutedEventArgs e) { optAuto = ((CheckBox)s).IsChecked == true; }));
            list.Children.Add(Chk(T("Запустити Розклад КПІ після встановлення", "Launch KPI Schedule when setup finishes"), optLaunch, delegate(object s, RoutedEventArgs e) { optLaunch = ((CheckBox)s).IsChecked == true; }));
            card.Child = list;
            sp.Children.Add(card);
            return sp;
        }

        FrameworkElement BodyProgress()
        {
            var sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            sp.Children.Add(Tb(uninstallMode ? T("Видаляємо…", "Removing…") : (freshInstall ? T("Встановлюємо…", "Installing…") : T("Оновлюємо…", "Updating…")), 22, cText, FontWeights.SemiBold, 0, 18));
            bar = new ProgressBar { Style = (Style)Resources["Bar"], Minimum = 0, Maximum = 100, Value = pct };
            sp.Children.Add(bar);
            var info = new DockPanel { Margin = new Thickness(0, 8, 0, 14) };
            pctText = Tb(pct + "%", 13, cSub); pctText.SetValue(DockPanel.DockProperty, Dock.Right);
            stageText = Tb("", 13, cSub);
            info.Children.Add(pctText); info.Children.Add(stageText);
            sp.Children.Add(info);

            stageDots.Clear(); stageLabels.Clear(); stageTicks.Clear();
            for (int i = 0; i < stageNames.Length; i++)
            {
                var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 5, 0, 5) };
                var dot = new Border { Width = 20, Height = 20, CornerRadius = new CornerRadius(10), BorderThickness = new Thickness(1.5), VerticalAlignment = VerticalAlignment.Center };
                var tick = (System.Windows.Shapes.Path)Icon("M5,10 L8.5,13.5 L15,6.5", "#FFFFFF", 12, 2);
                dot.Child = tick;
                var lab = Tb(stageNames[i], 14, cSub); lab.Margin = new Thickness(12, 0, 0, 0); lab.VerticalAlignment = VerticalAlignment.Center;
                row.Children.Add(dot); row.Children.Add(lab); sp.Children.Add(row);
                stageDots.Add(dot); stageLabels.Add(lab); stageTicks.Add(tick);
            }
            UpdateProgressUi();
            return sp;
        }

        void UpdateProgressUi()
        {
            if (bar == null || page != "progress") return;
            bar.Value = pct; pctText.Text = pct + "%";
            int cur = 0;
            for (int i = 0; i < stageNames.Length; i++)
            {
                int start = stageStart[i], end = i + 1 < stageStart.Length ? stageStart[i + 1] : 100;
                bool done = pct >= end, active = pct >= start && pct < end;
                if (active) { cur = i; }
                stageDots[i].Background = done ? B("#2E9E5B") : Brushes.Transparent;
                stageDots[i].BorderBrush = done ? B("#2E9E5B") : (active ? cAcc : cLine);
                stageTicks[i].Visibility = done ? Visibility.Visible : Visibility.Collapsed;
                stageLabels[i].Foreground = (done || active) ? cText : cSub;
            }
            stageText.Text = stageNames[cur];
        }

        FrameworkElement BodyDone()
        {
            var sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center, MaxWidth = 460 };
            sp.Children.Add(Round("#2E9E5B", "M3.5,8.4 L6.5,11.4 L12.5,4.6", 64));
            string title = uninstallMode ? T("Застосунок видалено", "App removed") : (freshInstall ? T("Усе готово", "All set") : T("Оновлено до ", "Updated to ") + (rel != null ? rel.Version : ""));
            string text = uninstallMode
                ? (optKeep ? T("Налаштування залишилися на комп'ютері.", "Your settings were kept on this computer.") : T("Разом із застосунком прибрано і налаштування.", "Settings were removed along with the app."))
                : T("Розклад КПІ у вашому меню «Пуск». Перед наступними оновленнями інсталятор спитає вас.", "KPI Schedule is in your Start menu. Setup will ask you before installing future updates.");
            var t = Tb(title, 24, cText, FontWeights.SemiBold, 16, 8); t.TextAlignment = TextAlignment.Center; sp.Children.Add(t);
            var d = Tb(text, 14, cSub); d.TextAlignment = TextAlignment.Center; d.LineHeight = 21; sp.Children.Add(d);
            if (!uninstallMode)
            {
                var c = Chk(T("Запустити Розклад КПІ", "Launch KPI Schedule"), optLaunch, delegate(object s, RoutedEventArgs e) { optLaunch = ((CheckBox)s).IsChecked == true; });
                c.HorizontalAlignment = HorizontalAlignment.Center; c.Margin = new Thickness(0, 14, 0, 0);
                sp.Children.Add(c);
            }
            return sp;
        }

        FrameworkElement BodyUpdate()
        {
            bool same = page == "same";
            var g = new Grid();
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition());
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.Children.Add(Tb(same ? T("Остання версія вже встановлена", "You have the latest version") : T("Доступне оновлення", "Update available"), 24, cText, FontWeights.SemiBold, 4, 14));
            var vs = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 14) };
            vs.Children.Add(Pill(T("Встановлено ", "Installed ") + installedVer, false));
            if (!same)
            {
                var arrow = Icon("M0,5 L16,5 M12,1 L16,5 L12,9", dark ? "#B0B5C2" : "#575C6B", 18, 1.5); ((FrameworkElement)arrow).Margin = new Thickness(12, 0, 12, 0); ((FrameworkElement)arrow).Height = 10;
                vs.Children.Add(arrow);
                vs.Children.Add(Pill(T("Нова ", "New ") + rel.Version, true));
            }
            Grid.SetRow(vs, 1); g.Children.Add(vs);
            var box = new StackPanel();
            box.Children.Add(Tb(T("Що нового", "What's new"), 13, cSub, null, 0, 8));
            var fr = new Border { Background = cField, BorderBrush = cLine, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(8) };
            var sv = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Padding = new Thickness(16, 12, 16, 12), Height = 190 };
            var tb = Tb(ChangeLog(), 13, cText); tb.LineHeight = 21; sv.Content = tb; fr.Child = sv; box.Children.Add(fr);
            Grid.SetRow(box, 2); g.Children.Add(box);
            var note = Tb(T("Налаштування і посилання на пари збережуться.", "Your settings and class links will be kept."), 12, cSub, null, 10, 6);
            Grid.SetRow(note, 3); g.Children.Add(note);
            return g;
        }

        UIElement Pill(string text, bool accent)
        {
            return new Border
            {
                Padding = new Thickness(10, 4, 10, 4), CornerRadius = new CornerRadius(4), BorderThickness = new Thickness(1),
                Background = accent ? cAcc : cCard, BorderBrush = accent ? cAcc : cLine,
                Child = Tb(text, 14, accent ? cAccText : cText, accent ? FontWeights.SemiBold : FontWeights.Normal)
            };
        }

        string ChangeLog()
        {
            if (rel == null || string.IsNullOrEmpty(rel.Body)) return T("Без опису змін.", "No release notes.");
            var sb = new StringBuilder();
            foreach (string raw in rel.Body.Replace("\r", "").Split('\n'))
            {
                string l = raw.Replace("**", "").Replace("`", "");
                if (l.StartsWith("- ")) l = "• " + l.Substring(2);
                l = l.TrimStart('#', ' ');
                sb.AppendLine(l);
            }
            return sb.ToString().Trim();
        }

        FrameworkElement BodyRemove()
        {
            var sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            sp.Children.Add(Tb(T("Видалити Розклад КПІ?", "Remove KPI Schedule?"), 24, cText, FontWeights.SemiBold, 0, 12));
            sp.Children.Add(Tb(T("Застосунок, ярлики та запис автозапуску буде видалено з цього комп'ютера.", "The app, shortcuts and the startup entry will be removed from this computer."), 14, cSub, null, 0, 16));
            var card = new Border { Background = cCard, BorderBrush = cLine, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(8), Padding = new Thickness(16, 6, 16, 6) };
            var p = new StackPanel();
            p.Children.Add(Tb(T("Зберегти налаштування і посилання на пари", "Keep settings and class links"), 14, cText));
            p.Children.Add(Tb(T("Знадобиться, якщо ви встановите застосунок знову.", "Handy if you install the app again."), 12, cSub, null, 2));
            card.Child = Chk(p, optKeep, delegate(object s, RoutedEventArgs e) { optKeep = ((CheckBox)s).IsChecked == true; });
            sp.Children.Add(card);
            return sp;
        }

        // ---------- logic ----------
        static int[] Parse(string v)
        {
            var parts = v.TrimStart('v', 'V').Split('.');
            var r = new int[3];
            for (int i = 0; i < 3 && i < parts.Length; i++) { int n; int.TryParse(parts[i], out n); r[i] = n; }
            return r;
        }
        static int Compare(string a, string b)
        {
            int[] x = Parse(a), y = Parse(b);
            for (int i = 0; i < 3; i++) if (x[i] != y[i]) return x[i] > y[i] ? 1 : -1;
            return 0;
        }

        static Release Fetch()
        {
            var req = (HttpWebRequest)WebRequest.Create("https://api.github.com/repos/" + Repo + "/releases/latest");
            req.UserAgent = "KpiScheduleSetup"; req.Accept = "application/vnd.github+json"; req.Timeout = 15000;
            string json;
            using (var resp = req.GetResponse())
            using (var rd = new StreamReader(resp.GetResponseStream(), Encoding.UTF8)) json = rd.ReadToEnd();
            var d = new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(json);
            var r = new Release();
            r.Tag = (string)d["tag_name"]; r.Version = r.Tag.TrimStart('v', 'V');
            r.Body = d.ContainsKey("body") ? d["body"] as string : "";
            foreach (object o in (ArrayList)d["assets"])
            {
                var a = (Dictionary<string, object>)o;
                string name = (string)a["name"];
                if (name.EndsWith("windows-x64.zip", StringComparison.OrdinalIgnoreCase))
                {
                    r.Url = (string)a["browser_download_url"]; r.Size = Convert.ToInt64(a["size"]);
                    break;
                }
            }
            if (r.Url == null) throw new Exception("No Windows asset in the latest release.");
            return r;
        }

        void StartCheck()
        {
            page = "check"; Render();
            var th = new Thread(delegate()
            {
                Release r = null;
                try { r = Fetch(); } catch { }
                Dispatcher.BeginInvoke(new Action(delegate
                {
                    rel = r;
                    if (r == null) page = "offline";
                    else if (installedExists)
                        page = Compare(r.Version, installedVer) > 0 ? "update" : "same";
                    else page = "welcome";
                    Render();
                }));
            });
            th.IsBackground = true; th.Start();
        }

        void SetStages(string[] names, int[] starts) { stageNames = names; stageStart = starts; }

        void Progress(int p)
        {
            Dispatcher.BeginInvoke(new Action(delegate { pct = Math.Max(pct, Math.Min(p, 100)); UpdateProgressUi(); }));
        }

        void StartInstall()
        {
            pct = 0; busy = true; page = "progress";
            SetStages(new[] { T("Завантаження ", "Downloading ") + rel.Version, T("Розпакування файлів", "Unpacking files"), T("Ярлики й автозапуск", "Shortcuts and startup"), T("Реєстрація у Windows", "Registering with Windows") }, new[] { 0, 60, 80, 95 });
            Render();
            var th = new Thread(delegate()
            {
                string err = null;
                try { DoInstall(); } catch (Exception ex) { err = ex.Message; }
                Dispatcher.BeginInvoke(new Action(delegate
                {
                    busy = false;
                    if (err == null) { pct = 100; page = "done"; installedExists = true; }
                    else { errorText = err; page = "fail"; }
                    Render();
                }));
            });
            th.IsBackground = true; th.Start();
        }

        static void KillApp()
        {
            foreach (var p in Process.GetProcessesByName(Path.GetFileNameWithoutExtension(AppExe)))
            {
                try { p.Kill(); p.WaitForExit(3000); } catch { }
            }
        }

        static void MakeLink(string lnk, string target, string workDir)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(lnk));
            dynamic sh = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
            dynamic l = sh.CreateShortcut(lnk);
            l.TargetPath = target; l.WorkingDirectory = workDir; l.IconLocation = target + ",0";
            l.Save();
        }

        string StartMenuLink() { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), T("Розклад КПІ", "KPI Schedule") + ".lnk"); }
        string DesktopLink() { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), T("Розклад КПІ", "KPI Schedule") + ".lnk"); }

        void DoInstall()
        {
            string zip = Path.Combine(Path.GetTempPath(), "kpi-schedule-" + Guid.NewGuid().ToString("N") + ".zip");
            try
            {
                // 1. download (0-60%)
                var req = (HttpWebRequest)WebRequest.Create(rel.Url);
                req.UserAgent = "KpiScheduleSetup"; req.Timeout = 30000; req.AllowAutoRedirect = true;
                using (var resp = req.GetResponse())
                using (var input = resp.GetResponseStream())
                using (var output = File.Create(zip))
                {
                    long total = resp.ContentLength > 0 ? resp.ContentLength : rel.Size, read = 0;
                    var buf = new byte[81920]; int n;
                    while ((n = input.Read(buf, 0, buf.Length)) > 0)
                    {
                        output.Write(buf, 0, n); read += n;
                        if (total > 0) Progress((int)(60.0 * read / total));
                    }
                }
                Progress(60);

                // 2. unpack (60-80%)
                KillApp();
                Directory.CreateDirectory(installDir);
                string exe = Path.Combine(installDir, AppExe);
                if (File.Exists(exe))
                {
                    foreach (string f in Directory.GetFiles(installDir)) if (!Path.GetFileName(f).Equals("uninstall.exe", StringComparison.OrdinalIgnoreCase)) try { File.Delete(f); } catch { }
                    foreach (string d in Directory.GetDirectories(installDir)) try { Directory.Delete(d, true); } catch { }
                }
                Progress(66);
                ZipFile.ExtractToDirectory(zip, installDir);
                if (!File.Exists(exe)) throw new Exception(T("Архів не містить " + AppExe + ".", "The archive doesn't contain " + AppExe + "."));
                Progress(80);

                // 3. shortcuts and autostart (80-95%)
                MakeLink(StartMenuLink(), exe, installDir);
                if (freshInstall)
                {
                    if (optDesktop) MakeLink(DesktopLink(), exe, installDir);
                    using (var k = Registry.CurrentUser.CreateSubKey(RunKey))
                    {
                        if (optAuto) k.SetValue("KpiSchedule", "\"" + exe + "\" --autostart");
                        else k.DeleteValue("KpiSchedule", false);
                    }
                }
                else if (File.Exists(DesktopLink())) MakeLink(DesktopLink(), exe, installDir);
                Progress(95);

                // 4. register (95-100%)
                string unexe = Path.Combine(installDir, "uninstall.exe");
                string self = Assembly.GetExecutingAssembly().Location;
                if (!self.Equals(unexe, StringComparison.OrdinalIgnoreCase)) File.Copy(self, unexe, true);
                using (var k = Registry.CurrentUser.CreateSubKey(RegKey)) { k.SetValue("Version", rel.Version); k.SetValue("InstallDir", installDir); }
                using (var k = Registry.CurrentUser.CreateSubKey(UninstKey))
                {
                    k.SetValue("DisplayName", T("Розклад КПІ", "KPI Schedule"));
                    k.SetValue("DisplayVersion", rel.Version);
                    k.SetValue("Publisher", "KPI Schedule contributors");
                    k.SetValue("InstallLocation", installDir);
                    k.SetValue("DisplayIcon", exe);
                    k.SetValue("UninstallString", "\"" + unexe + "\" --uninstall");
                    k.SetValue("URLInfoAbout", "https://github.com/" + Repo);
                    k.SetValue("NoModify", 1, RegistryValueKind.DWord);
                    k.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                }
                Progress(100);
            }
            finally { try { File.Delete(zip); } catch { } }
        }

        void StartUninstall()
        {
            pct = 0; busy = true; page = "progress";
            SetStages(new[] { T("Зупинка застосунку", "Stopping the app"), T("Видалення файлів", "Removing files"), T("Ярлики й автозапуск", "Shortcuts and startup"), T("Очищення реєстру", "Cleaning up the registry") }, new[] { 0, 20, 70, 90 });
            Render();
            var th = new Thread(delegate()
            {
                string err = null;
                try { DoUninstall(); } catch (Exception ex) { err = ex.Message; }
                Dispatcher.BeginInvoke(new Action(delegate
                {
                    busy = false;
                    if (err == null) { pct = 100; page = "done"; } else { errorText = err; page = "fail"; }
                    Render();
                }));
            });
            th.IsBackground = true; th.Start();
        }

        void DoUninstall()
        {
            KillApp();
            Progress(20);
            if (File.Exists(Path.Combine(installDir, AppExe)))
            {
                for (int i = 0; ; i++)
                {
                    try { Directory.Delete(installDir, true); break; }
                    catch { if (i >= 6) throw; Thread.Sleep(500); }
                }
            }
            Progress(70);
            try { File.Delete(StartMenuLink()); } catch { }
            try { File.Delete(DesktopLink()); } catch { }
            using (var k = Registry.CurrentUser.CreateSubKey(RunKey)) k.DeleteValue("KpiSchedule", false);
            Progress(90);
            Registry.CurrentUser.DeleteSubKeyTree(RegKey, false);
            Registry.CurrentUser.DeleteSubKeyTree(UninstKey, false);
            if (!optKeep)
            {
                string data = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "ua.kpi.schedule");
                try { if (Directory.Exists(data)) Directory.Delete(data, true); } catch { }
            }
            Progress(100);
        }

        void Finish()
        {
            if (uninstallMode)
            {
                string self = Assembly.GetExecutingAssembly().Location;
                try
                {
                    var psi = new ProcessStartInfo("cmd.exe", "/c ping -n 3 127.0.0.1 >nul & del /f /q \"" + self + "\"") { CreateNoWindow = true, UseShellExecute = false };
                    Process.Start(psi);
                } catch { }
            }
            else if (optLaunch)
            {
                try { Process.Start(new ProcessStartInfo(Path.Combine(installDir, AppExe)) { WorkingDirectory = installDir }); } catch { }
            }
            Close();
        }
    }
}
