using Microsoft.Win32;
using System.Runtime.InteropServices;
using System.Text.Json;
using Windows.Devices.Geolocation;

namespace Kveldslys;

internal static class Program
{
    [STAThread]
    static void Main(string[] args)
    {
        using var mutex = new Mutex(true, @"Local\Lhaarr.Kveldslys", out bool first);
        if (!first) return;
        ApplicationConfiguration.Initialize();
        using var panel = new TrayPanel(args.Contains("--login"), args.Contains("--smoke-test"));
        if (args.Contains("--smoke-test"))
        {
            panel.Show();
            Application.DoEvents();
            panel.Hide();
            return;
        }
        Application.Run();
    }
}

sealed class TrayPanel : Form
{
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint modifiers, Keys key);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h, int id);
    const string RunPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
    static readonly string FilePath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Kveldslys","settings.json");
    readonly Settings settings;
    readonly Display display = new();
    readonly NotifyIcon tray;
    readonly System.Windows.Forms.Timer timer = new() { Interval = 5000 };
    readonly System.Windows.Forms.Timer save = new() { Interval = 350 };
    readonly Label state, kelvin, light, message;
    readonly CheckBox power, fixedLight, login;
    readonly Slider warmth = new(true), brightness = new(false);
    readonly Button[] presets = new Button[7];
    readonly ComboBox mode, city;
    readonly DateTimePicker start, end;
    readonly Button locate;
    readonly Panel options;
    readonly ToolTip hints = new();
    bool updating, dialog, hotkeyError, disposed, dirty;
    static readonly Color Accent = Color.FromArgb(255,155,61);
    static readonly Color Surface = Color.FromArgb(48,47,51);

    static Settings Read()
    {
        try
        {
            var s = JsonSerializer.Deserialize<Settings>(File.ReadAllText(FilePath)) ?? new();
            if (s.Start is <0 or >=1440 || s.End is <0 or >=1440 || s.Mode is <0 or >2 ||
                s.Tint.Kelvin is <500 or >6500 || s.Tint.Light is <15 or >100) return new();
            return s;
        }
        catch (Exception) { return new(); }
    }

    void Save()
    {
        save.Stop();
        if (!dirty) return;
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(FilePath)!);
            File.WriteAllText(FilePath+".tmp",JsonSerializer.Serialize(settings));
            File.Move(FilePath+".tmp",FilePath,true);
            dirty = false;
        }
        catch (Exception) { message.Text = "Kunne ikke lagre innstillingene."; }
    }

    public TrayPanel(bool atLogin, bool smoke)
    {
        settings = smoke ? new() : Read();
        if (atLogin) settings.Enabled = false;
        SuspendLayout();
        AutoScaleDimensions = new SizeF(96,96);
        AutoScaleMode = AutoScaleMode.Dpi;
        Font = new Font("Segoe UI",10);
        BackColor = Color.FromArgb(30,29,32);
        ForeColor = Color.WhiteSmoke;
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.Manual;
        ShowInTaskbar = false;
        TopMost = true;
        Text = "Kveldslys";
        Icon = System.Drawing.Icon.ExtractAssociatedIcon(Application.ExecutablePath)!;
        ClientSize = new Size(370,326);

        Add(this,new Label {Text="Kveldslys",Font=new Font("Segoe UI",16,FontStyle.Bold)},20,14,200,34);
        state = Caption(this,"",20,49,310);
        power = Check(this,"På",275,17,75);
        power.CheckedChanged += (_,_) => { if (!updating) Toggle(); };
        Caption(this,"Varme",20,82,140);
        kelvin = Caption(this,"",220,82,130,true);
        Add(this,warmth,20,105,330,30);
        Caption(this,"Lysstyrke",20,144,140);
        light = Caption(this,"",220,144,130,true);
        Add(this,brightness,20,167,330,30);
        warmth.Changed += k => Set(settings.Tint with { Kelvin = k });
        brightness.Changed += b => Set(settings.Tint with { Light = b });
        for (int i=0; i<presets.Length; i++)
        {
            var p = Tint.Presets[i];
            var button = ActionButton(this,"",20+i*48,210,42,39,() => Set(p.Tint));
            button.BackColor = ColorTranslator.FromHtml(p.Color);
            button.AccessibleName = p.Name;
            hints.SetToolTip(button,$"{p.Name} · {p.Tint.Kelvin} K · {p.Tint.Light} %");
            presets[i] = button;
        }
        message = Caption(this,"",20,252,330);
        message.ForeColor = Accent;
        options = Add(this,new Panel {Visible=false},0,321,370,224);
        ActionButton(this,"Innstillinger",20,281,133,32,() => {
            options.Visible = !options.Visible;
            ClientSize = new Size(ClientSize.Width,LogicalToDeviceUnits(options.Visible ? 545 : 326));
            Position();
        });
        ActionButton(this,"Avslutt",255,281,95,32,Application.Exit);
        mode = Add(options,new ComboBox { DropDownStyle=ComboBoxStyle.DropDownList },20,8,330,30);
        mode.Items.AddRange(["Manuell","Klokkeslett","Solnedgang og daggry"]);
        mode.SelectedIndex = settings.Mode;
        start = Clock(20,settings.Start);
        end = Clock(200,settings.End);
        city = Add(options,new ComboBox {DropDownStyle=ComboBoxStyle.DropDownList},20,47,165,30);
        city.Items.Add("Velg sted");
        foreach (var place in Place.Cities) city.Items.Add(place.Name);
        if (settings.Place != null && !city.Items.Contains(settings.Place.Name)) city.Items.Add(settings.Place.Name);
        city.SelectedIndex = settings.Place == null ? 0 : city.Items.IndexOf(settings.Place.Name);
        city.SelectedIndexChanged += (_,_) => {
            if (updating || city.SelectedIndex < 0 || city.SelectedIndex > Place.Cities.Length) return;
            settings.Place = city.SelectedIndex == 0 ? null : Place.Cities[city.SelectedIndex-1];
            if (city.Items.Count > Place.Cities.Length+1) city.Items.RemoveAt(city.Items.Count-1);
            Changed();
        };
        locate = ActionButton(options,"Hent posisjon",192,46,158,30,Locate);
        mode.SelectedIndexChanged += (_,_) => { settings.Mode = mode.SelectedIndex; Changed(); };
        start.ValueChanged += (_,_) => { settings.Start = (int)start.Value.TimeOfDay.TotalMinutes; Changed(); };
        end.ValueChanged += (_,_) => { settings.End = (int)end.Value.TimeOfDay.TotalMinutes; Changed(); };
        login = Check(options,"Start ved innlogging med filteret av",20,88,335);
        try { using var key = Registry.CurrentUser.OpenSubKey(RunPath); login.Checked = key?.GetValue("Kveldslys") != null; }
        catch (Exception) { login.Enabled = false; }
        login.CheckedChanged += (_,_) => SetLogin();
        fixedLight = Check(options,"Fast baklys på 100 %",20,121,330);
        fixedLight.CheckedChanged += (_,_) => SetBacklight();
        Caption(options,"Ctrl + Alt + Shift + K   ·   Av/på",20,160,330);
        Caption(options,"Samme taster + ← → varme  /  ↑ ↓ lys",20,185,330);
        ResumeLayout(true);
        var menu = new ContextMenuStrip();
        menu.Items.Add("Åpne Kveldslys",null,(_,_) => OpenPanel());
        menu.Items.Add("Slå filter av/på",null,(_,_) => Toggle());
        menu.Items.Add("Avslutt",null,(_,_) => Application.Exit());
        tray = new NotifyIcon {Icon=Icon,Text=Text,ContextMenuStrip=menu,Visible=!smoke};
        tray.MouseClick += (_,e) => { if (e.Button == MouseButtons.Left) OpenPanel(); };
        Deactivate += (_,_) => { if (!dialog) Hide(); };
        save.Tick += (_,_) => Save();
        timer.Tick += (_,_) => RefreshFilter(true);
        if (!smoke)
        {
            Keys[] keys = [Keys.K,Keys.Left,Keys.Right,Keys.Up,Keys.Down];
            for (int i=0; i<keys.Length; i++)
                if (!RegisterHotKey(Handle,i+1,7,keys[i])) hotkeyError = true;
            timer.Start();
        }
        RefreshFilter(true);
    }

    static T Add<T>(Control parent,T control,int x,int y,int w,int h) where T:Control
    {
        control.SetBounds(x,y,w,h);
        parent.Controls.Add(control);
        return control;
    }
    static Label Caption(Control parent,string text,int x,int y,int width,bool right=false) =>
        Add(parent,new Label { Text=text,ForeColor=Color.Silver,AutoEllipsis=true,
            TextAlign=right ? ContentAlignment.MiddleRight : ContentAlignment.MiddleLeft },x,y,width,24);
    static CheckBox Check(Control parent,string text,int x,int y,int width) =>
        Add(parent,new CheckBox {Text=text,ForeColor=Color.WhiteSmoke,FlatStyle=FlatStyle.Flat},x,y,width,30);
    static Button ActionButton(Control parent,string text,int x,int y,int width,int height,Action action)
    {
        var button = Add(parent,new Button {Text=text,BackColor=Surface,ForeColor=Color.White,
            FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand},x,y,width,height);
        button.FlatAppearance.BorderSize = 0;
        button.Click += (_,_) => action();
        return button;
    }
    DateTimePicker Clock(int x,int minutes) => Add(options,new DateTimePicker {
        ShowUpDown=true,Format=DateTimePickerFormat.Custom,CustomFormat="HH:mm",
        Value=DateTime.Today.AddMinutes(minutes)},x,47,150,30);

    void Position()
    {
        var area = Screen.FromPoint(Cursor.Position).WorkingArea;
        Location = new Point(Math.Max(area.Left,area.Right-Width-12),Math.Max(area.Top,area.Bottom-Height-12));
    }
    void OpenPanel()
    {
        Position();
        Show();
        Position();
        Activate();
    }

    async void Locate()
    {
        dialog = true;
        locate.Enabled = false;
        try
        {
            if (await Geolocator.RequestAccessAsync() != GeolocationAccessStatus.Allowed)
                throw new UnauthorizedAccessException();
            var geo = new Geolocator { DesiredAccuracy = PositionAccuracy.Default };
            var position = await geo.GetGeopositionAsync(TimeSpan.FromMinutes(15),TimeSpan.FromSeconds(20));
            if (disposed) return;
            var p = position.Coordinate.Point.Position;
            settings.Place = new Place("Min posisjon",Math.Round(p.Latitude,1),Math.Round(p.Longitude,1));
            updating = true;
            if (!city.Items.Contains("Min posisjon")) city.Items.Add("Min posisjon");
            city.SelectedItem = "Min posisjon";
            updating = false;
            Changed();
        }
        catch (Exception) { if (!disposed) MessageBox.Show(this,"Fant ikke posisjonen. Velg en by i stedet.",Text); }
        finally { dialog = false; if (!disposed) locate.Enabled = true; }
    }

    void SetLogin()
    {
        if (updating) return;
        try
        {
            using var key = Registry.CurrentUser.CreateSubKey(RunPath);
            if (login.Checked) key.SetValue("Kveldslys",$"\"{Application.ExecutablePath}\" --login");
            else key.DeleteValue("Kveldslys",false);
        }
        catch (Exception)
        {
            updating = true;
            login.Checked = !login.Checked;
            updating = false;
            message.Text = "Kunne ikke endre oppstart.";
        }
    }

    void SetBacklight()
    {
        if (updating) return;
        dialog = true;
        display.Fixed = fixedLight.Checked && MessageBox.Show(this,
            "Skjermen kan bli mye lysere og bruke mer strøm. Bruk skyveknappen for å dimme. " +
            "PWM-flimmer kan fortsatt forekomme. Bruke fullt baklys mens filteret er aktivt?",
            Text,MessageBoxButtons.YesNo,MessageBoxIcon.Warning,MessageBoxDefaultButton.Button2) == DialogResult.Yes;
        dialog = false;
        RefreshFilter(true);
    }

    void Toggle() { settings.Enabled = !settings.Enabled; Changed(); }
    void Set(Tint tint) { settings.Tint = tint; Changed(); }
    void Changed()
    {
        dirty = true;
        save.Stop();
        save.Start();
        RefreshFilter(false);
    }

    void RefreshFilter(bool poll)
    {
        double strength = settings.Strength(DateTimeOffset.Now);
        display.Update(settings,strength,poll);
        updating = true;
        fixedLight.Checked = display.Fixed;
        power.Checked = settings.Enabled;
        power.Text = settings.Enabled ? "På" : "Av";
        var tint = settings.Tint;
        kelvin.Text = $"{tint.Kelvin} K";
        light.Text = $"{tint.Light} %";
        warmth.Set(tint.Kelvin);
        brightness.Set(tint.Light);
        for (int i=0; i<presets.Length; i++) presets[i].Text = Tint.Presets[i].Tint == tint ? "✓" : "";
        start.Visible = end.Visible = settings.Mode == 1;
        city.Visible = locate.Visible = settings.Mode == 2;
        state.Text = !settings.Enabled ? "Filter av" : strength == 0 ? "Venter på tidsplan" :
            $"Aktiv · {strength:P0}" + (display.Fixed ? "  ·  Fast baklys" : "");
        tray.Text = "Kveldslys · " + state.Text;
        message.Text = display.Error ?? (settings.Mode == 2 && settings.Place == null ? "Velg sted under Innstillinger" :
            hotkeyError ? "En eller flere hurtigtaster er i bruk" : "");
        updating = false;
    }

    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0x0312) // WM_HOTKEY
        {
            var t = settings.Tint;
            switch ((int)m.WParam)
            {
                case 1: Toggle(); break;
                case 2: Set(t with { Kelvin=Math.Max(500,t.Kelvin-250) }); break;
                case 3: Set(t with { Kelvin=Math.Min(6500,t.Kelvin+250) }); break;
                case 4: Set(t with { Light=Math.Min(100,t.Light+5) }); break;
                case 5: Set(t with { Light=Math.Max(15,t.Light-5) }); break;
            }
        }
        if (m.Msg == 0x0016 && m.WParam != IntPtr.Zero) { Save(); display.Dispose(); }
        base.WndProc(ref m);
    }

    protected override bool ProcessCmdKey(ref Message msg,Keys keyData)
    {
        if (keyData == Keys.Escape) { Hide(); return true; }
        return base.ProcessCmdKey(ref msg,keyData);
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing && !disposed)
        {
            disposed = true;
            timer.Stop();
            Save();
            if (IsHandleCreated) for (int i=1; i<=5; i++) UnregisterHotKey(Handle,i);
            display.Dispose();
            tray.Visible = false;
            tray.ContextMenuStrip?.Dispose();
            tray.Dispose();
            hints.Dispose();
            timer.Dispose();
            save.Dispose();
        }
        base.Dispose(disposing);
    }
}
