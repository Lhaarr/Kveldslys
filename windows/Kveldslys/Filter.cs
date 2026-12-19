using static System.Math;

namespace Kveldslys;

public record Place(string Name, double Latitude, double Longitude)
{
    public static readonly Place[] Cities = [
        new("Oslo",59.91,10.75), new("Stavanger",58.97,5.73), new("Bergen",60.39,5.32),
        new("Trondheim",63.43,10.4), new("Tromsø",69.65,18.96), new("Kristiansand",58.15,8)
    ];

    // Same NOAA fractional-year approximation as the macOS app.
    public double Strength(DateTimeOffset instant)
    {
        var utc = instant.UtcDateTime;
        double minutes = utc.TimeOfDay.TotalMinutes;
        double g = 2 * PI / (DateTime.IsLeapYear(utc.Year) ? 366 : 365)
            * (utc.DayOfYear - 1 + minutes / 1440 - 0.5);
        double eq = 229.18 * (0.000075 + 0.001868*Cos(g) - 0.032077*Sin(g)
            - 0.014615*Cos(2*g) - 0.040849*Sin(2*g));
        double dec = 0.006918 - 0.399912*Cos(g) + 0.070257*Sin(g)
            - 0.006758*Cos(2*g) + 0.000907*Sin(2*g)
            - 0.002697*Cos(3*g) + 0.00148*Sin(3*g);
        double hour = ((minutes + eq)/4 + Longitude - 180) * PI/180;
        double lat = Latitude * PI/180;
        double sine = Sin(lat)*Sin(dec) + Cos(lat)*Cos(dec)*Cos(hour);
        double elevation = Asin(Clamp(sine,-1,1))*180/PI;
        double t = Clamp((-0.833 - elevation)/(6 - 0.833),0,1);
        return t*t*(3-2*t);
    }
}

public record struct Tint(int Kelvin, int Light)
{
    public static readonly (string Name, Tint Tint, string Color)[] Presets = [
        ("Dagslys", new(6500,100), "#49B6E1"), ("Lesing", new(5000,95), "#4177CE"),
        ("Ettermiddag", new(4200,90), "#E4B239"), ("Solnedgang", new(3400,85), "#ED8229"),
        ("Kveld", new(2700,75), "#EA5920"), ("Stearinlys", new(1900,65), "#CD3530"),
        ("Natt", new(500,50), "#94212B")
    ];
    static readonly (int K, double G, double B)[] Points = [
        (500,0,0),(1000,.27,0),(1900,.51,0),(2700,.65,.34),
        (3400,.75,.53),(4200,.83,.69),(5000,.9,.81),(6500,1,1)
    ];

    public float[] Gains(double strength)
    {
        double k = 6500 + (Clamp(Kelvin,500,6500)-6500)*strength;
        double light = 1 + (Clamp(Light,15,100)-100)*strength/100;
        int i = 1;
        while (i < Points.Length-1 && Points[i].K < k) i++;
        var a = Points[i-1];
        var b = Points[i];
        double t = (k-a.K)/(b.K-a.K);
        return [(float)light, (float)(light*(a.G+t*(b.G-a.G))), (float)(light*(a.B+t*(b.B-a.B)))];
    }
}

public class Settings
{
    public bool Enabled { get; set; }
    public Tint Tint { get; set; } = new(3400,85);
    public int Mode { get; set; }
    public int Start { get; set; } = 1200;
    public int End { get; set; } = 420;
    public Place? Place { get; set; }

    public double Strength(DateTimeOffset now)
    {
        if (!Enabled) return 0;
        if (Mode == 2) return Place?.Strength(now) ?? 0;
        if (Mode != 1) return 1;
        int m = now.Hour*60 + now.Minute;
        bool inside = Start < End ? m >= Start && m < End : m >= Start || m < End;
        return inside ? 1 : 0;
    }
}
