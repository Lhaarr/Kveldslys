using System.Drawing.Drawing2D;

namespace Kveldslys;

sealed class Slider : Control
{
    readonly int min, max, step;
    readonly bool warm;
    public int Value { get; private set; }
    public event Action<int>? Changed;
    public Slider(bool warmth)
    {
        warm = warmth;
        (min,max,step) = warm ? (500,6500,50) : (15,100,1);
        DoubleBuffered = true;
        TabStop = true;
        Cursor = Cursors.Hand;
        AccessibleRole = AccessibleRole.Slider;
        AccessibleName = warm ? "Varme" : "Lysstyrke";
    }

    public void Set(int value)
    {
        Value = Math.Clamp(value,min,max);
        AccessibleDescription = Value + (warm ? " K" : " %");
        Invalidate();
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        float r = Height*.33f, y = Height/2f;
        float fraction = (float)(Value-min)/(max-min);
        float x = r + (Width-2*r)*(warm ? 1-fraction : fraction);
        using var gradient = new LinearGradientBrush(ClientRectangle,Color.Gray,Color.White,0f);
        if (warm) gradient.InterpolationColors = new ColorBlend {
            Colors = [Color.SkyBlue,Color.Gold,Color.DarkOrange,Color.IndianRed],
            Positions = [0,.38f,.68f,1]
        };
        using var track = new Pen(gradient,Height*.22f) { StartCap=LineCap.Round,EndCap=LineCap.Round };
        g.DrawLine(track,r,y,Width-r,y);
        g.FillEllipse(Brushes.White,x-r,y-r,2*r,2*r);
        if (Focused) ControlPaint.DrawFocusRectangle(g,ClientRectangle,Color.White,BackColor);
    }

    void MoveTo(int x)
    {
        double t = Math.Clamp((x-Height*.33)/(Width-Height*.66),0,1);
        Changed?.Invoke(min + (int)Math.Round((warm ? 1-t : t)*(max-min)/step)*step);
    }
    protected override void OnMouseDown(MouseEventArgs e)
    {
        if (e.Button != MouseButtons.Left) return;
        Focus();
        Capture = true;
        MoveTo(e.X);
    }
    protected override void OnMouseMove(MouseEventArgs e)
    {
        if (Capture && e.Button == MouseButtons.Left) MoveTo(e.X);
    }
    protected override void OnMouseUp(MouseEventArgs e) => Capture = false;
    protected override bool IsInputKey(Keys keyData) => keyData is Keys.Left or Keys.Right || base.IsInputKey(keyData);
    protected override void OnKeyDown(KeyEventArgs e)
    {
        if (e.KeyCode is Keys.Left or Keys.Right)
            Changed?.Invoke(Math.Clamp(Value + ((e.KeyCode == Keys.Left) == warm ? step : -step),min,max));
    }
    protected override void OnGotFocus(EventArgs e) => Invalidate();
    protected override void OnLostFocus(EventArgs e) => Invalidate();
}
