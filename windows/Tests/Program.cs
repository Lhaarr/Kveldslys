using Kveldslys;
using System.Text.Json;

static void Check(bool ok, string name)
{
    if (!ok) throw new Exception(name);
}

Check(new Tint(500,50).Gains(1).SequenceEqual(new float[]{.5f,0,0}),"Natt");
Check(new Tint(2700,65).Gains(0).SequenceEqual(new float[]{1,1,1}),"Nøytral");
Check(new Tint(1900,65).Gains(1).SequenceEqual(new float[]{.65f,.3315f,0}),"Stearinlys");
float green = 0, blue = 0;
for (int k=500;k<=6500;k+=50)
{
    var rgb = new Tint(k,100).Gains(1);
    Check(rgb[0]==1 && rgb[1]>=green && rgb[2]>=blue && rgb[1]>=rgb[2],"Fargerekkefølge");
    green=rgb[1]; blue=rgb[2];
}
var s = new Settings {Mode=1,Enabled=true};
var day = DateTimeOffset.Parse("2026-12-21T00:00:00Z");
for (int m=0;m<1440;m++)
{
    var now = day.AddMinutes(m);
    Check(s.Strength(now)==(m>=1200 || m<420 ? 1 : 0),"Midnatt");
}
s.End = s.Start;
Check(s.Strength(day)==1,"Hele døgnet");
s.Mode=2;
Check(s.Strength(day)==0,"Ingen posisjon");
s.Place=Place.Cities[0];
Check(s.Strength(day.AddHours(11))==0,"Oslo dag");
Check(s.Strength(day.AddHours(14.5)) is >0 and <1,"Skumring");
Check(s.Strength(day.AddHours(16))==1,"Oslo natt");
s.Place=Place.Cities[4];
Check(s.Strength(day.AddHours(11))>0,"Mørketid");
Check(s.Strength(DateTimeOffset.Parse("2026-06-21T22:45:00Z"))==0,"Midnattssol");
s.Enabled=false;
Check(s.Strength(day)==0,"Av");
var loaded = JsonSerializer.Deserialize<Settings>(JsonSerializer.Serialize(s))!;
Check(loaded.Tint==s.Tint && loaded.Place==s.Place,"Lagring");
Console.WriteLine("Alle filtertestene bestod.");
