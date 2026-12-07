from pathlib import Path
from itertools import count
from math import sin, cos, tau, atan2, hypot, pi, sqrt
import xml.etree.ElementTree as ET
import random

directory = Path(__file__).resolve().parent
doc = ET.Element("roblox", {"version": "4"})
ids = count(1)

# ---- Material enum values -------------------------------------------------
PLASTIC, SMOOTH, NEON, CONCRETE, ROCK, SANDSTONE, SNOW = 256, 272, 288, 816, 896, 912, 1328
METAL, CORRODED, GRASS, SAND, ASPHALT, GLASS, SLATE, PAVEMENT = 1088, 1040, 1280, 1296, 1376, 1568, 800, 836

def prop(properties, kind, name, value):
    node = ET.SubElement(properties, kind, name=name)
    if isinstance(value, dict):
        for field, val in value.items():
            ET.SubElement(node, field).text = str(val)
    else:
        node.text = str(value)
    return node

def item(parent, cls, name, *properties):
    node = ET.SubElement(parent, "Item", {"class": cls, "referent": f"RBX{next(ids)}"})
    fields = ET.SubElement(node, "Properties")
    prop(fields,"string","Name",name)
    for entry in properties:
        prop(fields, *entry)
    return node

def vec(xyz):
    return dict(zip(("X","Y","Z"),xyz))

def rot(yaw=0, pitch=0):
    """Ry(yaw) * Rx(pitch), row-major. Positive pitch tilts the nose (-Z) upward."""
    c, s, cp, sp = cos(yaw), sin(yaw), cos(pitch), sin(pitch)
    return (c, s*sp, s*cp, 0, cp, -sp, -s, c*sp, c*cp)

def cf(xyz, yaw=0, pitch=0):
    return {**vec(xyz), **dict(zip(("R00","R01","R02","R10","R11","R12","R20","R21","R22"), rot(yaw,pitch)))}

def rgb(color):
    r,g,b = color
    return (255<<24)|(r<<16)|(g<<8)|b

def c3(color):
    return dict(zip("RGB",[v/255 for v in color]))

def part(parent, name, xyz, size, color, yaw=0, material=PLASTIC, collide=True, transparency=0,
         cls="Part", pitch=0, ball=False, reflectance=0):
    extra = []
    if ball: extra.append(("token","shape",0))
    if reflectance: extra.append(("float","Reflectance",reflectance))
    return item(parent,cls,name,
                ("Vector3","size",vec(size)),("CoordinateFrame","CFrame",cf(xyz,yaw,pitch)),
                ("Color3uint8","Color3uint8",rgb(color)),("token","Material",material),
                ("bool","Anchored","true"),("bool","CanCollide",str(collide).lower()),
                ("float","Transparency",transparency),("token","TopSurface",0),("token","BottomSurface",0),
                *extra)

def light(parent, color, brightness, rng):
    item(parent,"PointLight","PointLight",("float","Brightness",brightness),("float","Range",rng),
         ("Color3","Color",c3(color)),("bool","Shadows","false"))

def sign(parent, name, xyz, size, words, accent, yaw=0):
    backing = part(parent,name,xyz,size,(21,29,45),yaw)
    surface = item(backing,"SurfaceGui","SurfaceGui",("token","Face",2),
                   ("Vector2","CanvasSize",{"X":960,"Y":240}),("float","LightInfluence",0))
    item(surface,"TextLabel","TextLabel",("string","Text",words),("bool","TextScaled","true"),
         ("float","BackgroundTransparency",1),("Color3","TextColor3",c3(accent)),
         ("UDim2","Size",{"XS":.93,"XO":0,"YS":.8,"YO":0}),
         ("UDim2","Position",{"XS":.035,"XO":0,"YS":.1,"YO":0}),("token","Font",4))
    return backing

def prompt(parent, name):
    item(parent,"ProximityPrompt","ProximityPrompt",("string","ActionText","Join / Leave Queue"),
         ("string","ObjectText",name),("float","MaxActivationDistance",12),("bool","RequiresLineOfSight","false"))

# ---- Track geometry ---------------------------------------------------------
def catmull(points, per=48):
    """Closed centripetal Catmull-Rom spline (no overshoot / loops on uneven spacing)."""
    n, out = len(points), []
    d = lambda a, b: max(hypot(a[0]-b[0], a[1]-b[1]), 1e-6) ** .5
    mix = lambda a, b, wa, wb: (a[0]*wa+b[0]*wb, a[1]*wa+b[1]*wb)
    for i in range(n):
        p0, p1, p2, p3 = (points[(i+k-1) % n] for k in range(4))
        t0 = 0; t1 = t0+d(p0,p1); t2 = t1+d(p1,p2); t3 = t2+d(p2,p3)
        for j in range(per):
            t = t1+(t2-t1)*j/per
            a1 = mix(p0,p1,(t1-t)/(t1-t0),(t-t0)/(t1-t0))
            a2 = mix(p1,p2,(t2-t)/(t2-t1),(t-t1)/(t2-t1))
            a3 = mix(p2,p3,(t3-t)/(t3-t2),(t-t2)/(t3-t2))
            b1 = mix(a1,a2,(t2-t)/(t2-t0),(t-t0)/(t2-t0))
            b2 = mix(a2,a3,(t3-t)/(t3-t1),(t-t1)/(t3-t1))
            out.append(mix(b1,b2,(t2-t)/(t2-t1),(t-t1)/(t2-t1)))
    return out

def resample(dense, spacing):
    n = len(dense)
    cum = [0.0]
    for i in range(n):
        a, b = dense[i], dense[(i+1) % n]
        cum.append(cum[-1]+hypot(b[0]-a[0], b[1]-a[1]))
    total = cum[-1]
    pieces = round(total/spacing)
    step = total/pieces
    out, j = [], 0
    for k in range(pieces):
        target = k*step
        while cum[j+1] < target: j += 1
        f = (target-cum[j])/(cum[j+1]-cum[j])
        a, b = dense[j], dense[(j+1) % n]
        out.append((a[0]+(b[0]-a[0])*f, a[1]+(b[1]-a[1])*f))
    return out, total

def smooth(a, b, x):
    t = min(1, max(0, (x-a)/(b-a)))
    return t*t*(3-2*t)

def analyse(name, samples, spacing):
    n = len(samples)
    radius, sep = 1e9, 1e9
    for i in range(n):
        a, b, c = samples[i-2], samples[i], samples[(i+2) % n]
        v1, v2 = (b[0]-a[0], b[1]-a[1]), (c[0]-b[0], c[1]-b[1])
        ang = abs(atan2(v1[0]*v2[1]-v1[1]*v2[0], v1[0]*v2[0]+v1[1]*v2[1]))
        if ang > 1e-4: radius = min(radius, 2*spacing/ang)
        for j in range(i+1, n):
            if min(j-i, n-(j-i)) > 28:
                sep = min(sep, hypot(samples[i][0]-samples[j][0], samples[i][1]-samples[j][1]))
    print(f"  {name}: min corner radius {radius:.0f}, min separation between distant sections {sep:.0f}")
    return radius, sep

# ---- Tracks -------------------------------------------------------------------
# (x, z) waypoints relative to the track centre. The first two points define the
# start straight: waypoints 1->2->3 are collinear so the grid sits on a dead-straight road.
HARBOR = [(-250,350),(-100,350),(150,350),(350,350),(480,290),(520,170),(430,60),(280,20),(160,100),
          (60,40),(-40,-30),(60,-110),(220,-150),(400,-170),(500,-250),(470,-350),(330,-390),(130,-360),
          (-60,-390),(-230,-350),(-360,-250),(-330,-120),(-430,-30),(-520,60),(-500,200),(-400,300)]
EMBER = [(-320,-400),(-170,-400),(100,-400),(350,-400),(520,-350),(600,-230),(560,-110),(430,-50),
         (280,-90),(190,-10),(240,100),(380,170),(560,200),(640,300),(580,420),(420,450),(260,380),
         (130,300),(-20,330),(-110,430),(-280,440),(-400,370),(-380,250),(-230,200),(-110,120),
         (-120,0),(-260,-60),(-420,-30),(-560,40),(-640,-80),(-620,-230),(-520,-340)]
CITY = [(-300,380),(-150,380),(100,380),(350,380),(520,330),(580,200),(520,60),(380,0),(240,40),(220,150),
        (330,210),(300,260),(150,230),(20,200),(-100,300),(-250,230),(-120,100),(-250,-40),(-120,-160),
        (50,-90),(180,-190),(80,-330),(-60,-400),(-250,-380),(-400,-280),(-520,-170),(-600,-30),(-540,120),(-450,300)]
SNOW = [(-350,-420),(-200,-420),(50,-420),(300,-420),(470,-380),(560,-280),(520,-160),(380,-110),(300,-20),
        (390,70),(540,120),(620,230),(560,350),(410,400),(260,330),(150,230),(30,260),(-40,370),(-190,430),
        (-340,380),(-410,270),(-300,170),(-150,100),(-120,-20),(-250,-90),(-420,-70),(-560,-130),(-600,-260),(-520,-370)]

layouts = [
    dict(name="Harbor Sprint", cx=-1600, cz=0, pts=HARBOR, laps=2, hill=34, hills=3, accent=(74,239,224),
         theme="harbor", lamp=(205,228,255)),
    dict(name="Ember Loop", cx=1600, cz=0, pts=EMBER, laps=2, hill=46, hills=3, accent=(255,167,89),
         theme="desert", lamp=(255,176,104)),
    dict(name="Neon Downtown", cx=0, cz=2500, pts=CITY, laps=2, hill=22, hills=4, accent=(255,64,200),
         theme="city", lamp=(190,150,255)),
    dict(name="Frostbite Pass", cx=0, cz=-2500, pts=SNOW, laps=2, hill=55, hills=3, accent=(150,205,255),
         theme="snow", lamp=(205,228,255)),
]

SPACING, ROAD_W = 12.0, 32.0
RED, WHITE = (196,34,42), (232,236,240)

workspace = item(doc,"Workspace","Workspace")
world = item(workspace,"Folder","Midnight Circuit")
garage = item(world,"Folder","Garage")
portals = item(garage,"Folder","Portals")
tracks = item(world,"Folder","Tracks")
cyan = (74,239,224)

# Garage: large plaza surrounded by forest and mountains
part(garage,"Foundation",(0,-1,5),(200,2,160),(31,42,57),material=CONCRETE)
part(garage,"Spawn",(0,.25,23),(10,.5,8),(49,69,90),cls="SpawnLocation")
sign(garage,"Title",(0,14,-70),(90,11,1),"MIDNIGHT CIRCUIT",(223,242,255))
for x in (-99,99):
    part(garage,"Side wall",(x,2,5),(2,4,156),(18,27,43),material=CONCRETE)
    part(garage,"Side lighting",(x,4.15,5),(2,.2,156),cyan,material=NEON)
part(garage,"Back frame",(0,1,-74),(200,2,2),(18,27,43),material=CONCRETE)
for x in (-11,11):
    part(garage,"Walkway line",(x,.035,12),(0.18,.07,60),(91,117,143),collide=False)
for x in (-80,-40,40,80):
    part(garage,"Tower",(x,8,-70),(3,16,3),(25,38,59),material=METAL)
    part(garage,"Tower light",(x,16.1,-70),(3,.2,3),cyan,material=NEON)
for x in (-85,-60,60,85):
    for z in (0,40):
        part(garage,"Plaza pole",(x,6,z),(.7,12,.7),(58,64,72),material=METAL,collide=False)
        lamp = part(garage,"Plaza lamp",(x,12.2,z),(2.4,.3,2.4),(205,228,255),material=NEON,collide=False)
        light(lamp,(205,228,255),2.2,50)
free = part(garage,"FreeDrive",(72,.25,30),(14,.5,12),(35,53,74))
item(free,"ProximityPrompt","ProximityPrompt",("string","ActionText","Drive Garage Car"),
     ("string","ObjectText","Free roam"),("float","MaxActivationDistance",12),("bool","RequiresLineOfSight","false"))
sign(garage,"FreeDrive sign",(72,5.6,23),(20,4.3,.85),"GARAGE DRIVE",(255,214,90))
for side in (-1,1):
    part(garage,"Free column",(72+side*8,3,23),(1.4,6,2),(255,214,90),material=NEON)
part(garage,"FreeSpawn",(0,0,48),(10,.2,10),(0,0,0),collide=False,transparency=1)
boards = item(garage,"Folder","Boards")
for k,(nm,title,col,bx,bz,byaw) in enumerate([("Laps","FASTEST LAP",(74,239,224),-93,-5,pi/2),
                                                ("Wins","MOST WINS",(255,214,90),-93,35,pi/2),
                                                ("Time","MOST TIME PLAYED",(255,120,200),93,15,-pi/2)]):
    b = part(boards,nm,(bx,10,bz),(24,13.2,1),(14,18,28),byaw,material=SMOOTH)
    face = item(b,"SurfaceGui","SurfaceGui",("token","Face",2),("Vector2","CanvasSize",{"X":800,"Y":440}),("float","LightInfluence",0))
    item(face,"TextLabel","Title",("string","Text",title),("bool","TextScaled","true"),("float","BackgroundTransparency",1),
         ("Color3","TextColor3",c3(col)),("UDim2","Size",{"XS":.94,"XO":0,"YS":.15,"YO":0}),
         ("UDim2","Position",{"XS":.03,"XO":0,"YS":.02,"YO":0}),("token","Font",4))
    item(face,"TextLabel","Rows",("string","Text","Loading..."),("int","TextSize",30),("float","BackgroundTransparency",1),
         ("Color3","TextColor3",c3((226,234,246))),("UDim2","Size",{"XS":.94,"XO":0,"YS":.8,"YO":0}),
         ("UDim2","Position",{"XS":.04,"XO":0,"YS":.19,"YO":0}),("token","Font",10),
         ("token","TextXAlignment",0),("token","TextYAlignment",0))
    for side in (-1,1):
        part(boards,"Board leg",(bx+side*10*cos(byaw),4,bz-side*10*sin(byaw)),(1.2,8,1.2),(40,46,58),byaw,material=METAL)
    part(boards,"Board trim",(bx,16.8,bz),(24.6,.4,1.4),col,byaw,material=NEON,collide=False)
podium = item(garage,"Folder","Podium")
for nm,px,ph,col in (("First",0,6,(255,205,64)),("Second",-14,4,(200,206,214)),("Third",14,3,(205,127,50))):
    blk = part(podium,nm,(px,ph/2,-52),(12,ph,12),col,material=METAL)
    part(podium,"Podium trim",(px,ph+.1,-46.1),(12,.2,.3),col,material=NEON,collide=False)
    tag = item(blk,"BillboardGui","Tag",("UDim2","Size",{"XS":0,"XO":300,"YS":0,"YO":70}),
               ("Vector3","StudsOffset",vec((0,ph/2+9,0))),("bool","AlwaysOnTop","true"),("bool","Enabled","false"))
    item(tag,"TextLabel","Label",("string","Text",""),("bool","TextScaled","true"),("float","BackgroundTransparency",1),
         ("Color3","TextColor3",c3(col)),("UDim2","Size",{"XS":1,"XO":0,"YS":1,"YO":0}),("token","Font",4),
         ("float","TextStrokeTransparency",.3))
grng = random.Random(99)
part(garage,"Meadow",(0,-2.1,0),(560,4,560),(70,104,56),material=GRASS)
def in_plaza(px, pz):
    return abs(px) < 112 and -85 < pz < 92
for _ in range(520):  # pine forest
    px, pz = grng.uniform(-270,270), grng.uniform(-270,270)
    if in_plaza(px,pz): continue
    h = grng.uniform(14,30)
    part(garage,"Trunk",(px,h*.2,pz),(1.6,h*.4,1.6),(84,60,42),material=PLASTIC,collide=False)
    for tier in range(4):
        w = (h*.5)*(1-tier*.22)
        part(garage,"Pine foliage",(px,h*.35+tier*h*.17,pz),(w,h*.2,w),
             (grng.randint(28,44),grng.randint(78,104),grng.randint(40,56)),grng.uniform(0,pi),
             material=GRASS,collide=False)
for _ in range(25):  # boulders
    px, pz = grng.uniform(-260,260), grng.uniform(-260,260)
    if in_plaza(px,pz): continue
    r = grng.uniform(2,6)
    part(garage,"Boulder",(px,r*.4,pz),(r*2,r*1.2,r*1.6),(118,118,122),grng.uniform(0,pi),material=ROCK,ball=True)
for k in range(16):  # mountain ring
    ang = tau*k/16+grng.uniform(-.1,.1)
    dist = grng.uniform(310,350)
    px, pz = cos(ang)*dist, sin(ang)*dist
    base, y = grng.uniform(160,230), 0
    height = grng.uniform(170,300)
    yaw = grng.uniform(0,pi)
    tiers = 6
    for t in range(tiers):
        th = height/tiers
        w = base*(1-t/tiers*.92)
        top = t >= tiers-2
        part(garage,"Mountain",(px,y+th/2,pz),(w,th+2,w*.9),(236,240,246) if top else (92+t*4,94+t*4,100+t*4),
             yaw,material=SNOW if top else ROCK,collide=False)
        y += th

def build_track(index, spec):
    name, cx, cz, accent = spec["name"], spec["cx"], spec["cz"], spec["accent"]
    harbor = spec["theme"] == "harbor"
    rng = random.Random(index+7)
    x = (-72,-24,24,72)[index]
    theme = spec["theme"]
    portal = item(portals,"Folder",name)
    pad = part(portal,"Pad",(x,.25,-12),(15,.5,12),(35,53,74))
    prompt(pad,name)
    # big, high-contrast sign above the arch (white text on dark, accent trim; sits clear of the neon)
    psign = sign(portal,"Sign",(x,10.6,-17),(22,6.4,.8),name.upper(),(244,248,255))
    part(portal,"Sign trim",(x,7.55,-17),(22.4,.35,1.1),accent,material=NEON,collide=False)
    part(portal,"Sign trim top",(x,13.85,-17),(22.4,.35,1.1),accent,material=NEON,collide=False)
    for side in (-1,1):
        part(portal,"Sign post",(x+side*8,7.3,-17),(1,.5,1),(40,46,58),material=METAL)
    for side in (-1,1):
        part(portal,"Portal column",(x+side*8,3,-17),(1.4,6,2),accent,material=NEON)
        part(portal,"Portal strip",(x+side*7,.54,-11),(.26,.12,10),accent,material=NEON,collide=False)
    part(portal,"Portal header",(x,6.85,-17),(17,.35,1.8),accent,material=NEON)

    # centre line + elevation profile
    dense = catmull(spec["pts"])
    samples, total = resample(dense, SPACING)
    n = len(samples)
    radius, sep = analyse(name, samples, SPACING)
    heights = []
    for k in range(n):
        u = k/n
        window = smooth(.035,.10,u)*(1-smooth(.90,.965,u))
        wave = .5-.5*cos(tau*spec["hills"]*u)
        heights.append(spec["hill"]*window*wave*(.7+.3*sin(tau*5*u+.7)))
    gate_count = max(4, round(total/450))
    gate_at = {round(g*n/gate_count): g+1 for g in range(gate_count)}
    limit = round(spec["laps"]*total/34+40)

    course = item(tracks,"Folder",name)
    item(course,"IntValue","Laps",("int64","Value",spec["laps"]))
    item(course,"NumberValue","TimeLimit",("double","Value",limit))
    road = item(course,"Folder","Road")
    gates = item(course,"Folder","Gates")
    lights = item(course,"Folder","Lights")
    scenery = item(course,"Folder","Scenery")
    part(course,"Holding",(cx,-18,cz),(10,1,10),(0,0,0),transparency=1)

    world_pts = [(cx+px, cz+pz) for px, pz in samples]
    xs, zs = [p[0] for p in world_pts], [p[1] for p in world_pts]
    minx, maxx, minz, maxz = min(xs), max(xs), min(zs), max(zs)
    margin = {"harbor":110,"desert":330,"city":170,"snow":330}[theme]
    gx, gz = (minx+maxx)/2, (minz+maxz)/2
    gw, gd = maxx-minx+2*margin, maxz-minz+2*margin
    if harbor:
        part(scenery,"Seabed",(gx,-8,gz),(2200,1,2200),(8,22,32))
        part(scenery,"Water",(gx,-3.5,gz),(2200,2,2200),(20,70,94),material=GLASS,collide=False,
             transparency=.18,reflectance=.35)
        part(scenery,"Quay",(gx,-2,gz),(gw,4,gd),(74,80,86),material=CONCRETE)
    elif theme == "city":
        part(scenery,"Pavement",(gx,-2,gz),(gw,4,gd),(30,32,38),material=PAVEMENT)
    elif theme == "snow":
        part(scenery,"Snowfield",(gx,-2,gz),(gw,4,gd),(228,234,243),material=SNOW)
    else:
        part(scenery,"Desert",(gx,-2,gz),(gw,4,gd),(190,136,88),material=SAND)

    def clear(px, pz, gap):
        return all((px-sx)**2+(pz-sz)**2 > gap*gap for sx, sz in world_pts)

    for i in range(n):
        a, b = samples[i], samples[(i+1) % n]
        ha, hb = heights[i], heights[(i+1) % n]
        dx, dz = b[0]-a[0], b[1]-a[1]
        run = hypot(dx,dz)
        yaw, pitch = atan2(-dx,-dz), atan2(hb-ha,run)
        plen = hypot(run,hb-ha)
        mx, mz, mh = cx+(a[0]+b[0])/2, cz+(a[1]+b[1])/2, (ha+hb)/2
        base = (mx, mh+.24+(.01 if i%2 else 0), mz)       # point on the road surface at the piece centre
        c, s, cp, sp = cos(yaw), sin(yaw), cos(pitch), sin(pitch)
        def at(lx, ly, lz):
            return (base[0]+c*lx+s*sp*ly+s*cp*lz, base[1]+cp*ly-sp*lz, base[2]-s*lx+c*sp*ly+c*cp*lz)
        thick = .5
        part(road,f"Asphalt {i+1:03}",at(0,-thick/2,0),(ROAD_W,thick,plen+2.5),(36,38,43),yaw,
             material=ASPHALT,pitch=pitch,reflectance=.18)
        for side in (-1,1):
            part(scenery,"Curb",at(side*15.3,.07,0),(1.4,.14,plen+.4),RED if i%2 else WHITE,yaw,
                 material=SMOOTH,collide=False,pitch=pitch)
            part(scenery,"Edge line",at(side*13.6,.02,0),(.35,.03,plen+.4),(224,227,231),yaw,
                 material=SMOOTH,collide=False,pitch=pitch)
            part(scenery,"Barrier",at(side*17.7,.65,0),(1,1.3,plen+.3),(148,150,154),yaw,
                 material=CONCRETE,collide=False,pitch=pitch)
            if i%3 == 0:
                part(scenery,"Barrier light",at(side*17.7,1.34,0),(.34,.1,plen*.55),accent,yaw,
                     material=NEON,collide=False,pitch=pitch)
        if i%2 == 0:
            part(scenery,"Lane dash",at(0,.02,0),(.3,.03,plen*.45),(214,214,206),yaw,
                 material=SMOOTH,collide=False,pitch=pitch)
        if mh > 4 and i%3 == 0:
            part(scenery,"Support",(mx,(mh-.3)/2,mz),(6,mh-.3,6),(112,114,118) if harbor else (150,100,74),
                 yaw,material=CONCRETE if harbor else SANDSTONE)
        if i%8 == 4:
            side = 1 if (i//8)%2 == 0 else -1
            px, py, pz = at(side*21.5,0,0)
            part(scenery,"Lamp pole",(px,py+7,pz),(.7,14,.7),(58,64,72),yaw,material=METAL,collide=False)
            ax, ay, az = px-side*2.4*c, py+14.1, pz+side*2.4*s
            part(scenery,"Lamp arm",(ax,ay,az),(5,.4,.4),(58,64,72),yaw,material=METAL,collide=False)
            lamp = part(scenery,"Lamp",(px-side*4.4*c,py+13.8,pz+side*4.4*s),(2.4,.3,1.2),spec["lamp"],yaw,
                        material=NEON,collide=False)
            light(lamp,spec["lamp"],2.4,62)
        if i in gate_at:
            number = gate_at[i]
            part(gates,str(number),(mx,mh,mz),(ROAD_W,.1,1),accent,yaw,collide=False,transparency=1)
            if number == 1:
                for side in (-1,1):
                    px, py, pz = at(side*19,0,0)
                    part(scenery,"Gantry leg",(px,py+9,pz),(2.2,18,2.2),(52,58,68),yaw,material=METAL,collide=False)
                gx0, gy0, gz0 = at(0,0,0)
                sign(scenery,"Start sign",(gx0,gy0+16.5,gz0),(42,5,1.6),"START  /  FINISH",accent,yaw)
                hx, hy, hz = at(0,11.6,.3)
                part(scenery,"Light housing",(hx,hy,hz),(26,3.6,.8),(12,13,16),yaw,material=SMOOTH,collide=False)
                for k, lx in enumerate((-9,-3,3,9)):
                    qx, qy, qz = at(lx,11.6,.9)
                    lamp = part(lights,str(k+1),(qx,qy,qz),(2.4,2.4,.5),(45,12,12),yaw,material=SMOOTH,collide=False)
                    item(lamp,"PointLight","PointLight",("float","Brightness",3),("float","Range",35),
                         ("Color3","Color",c3((255,40,40))),("bool","Shadows","false"),("bool","Enabled","false"))
                part(scenery,"Gantry light",(gx0,gy0+13.8,gz0),(42,.35,.5),accent,yaw,material=NEON,collide=False)
                for stripe in range(16):
                    offset = stripe*2-15
                    for row in (0,1):
                        offz = row-.5
                        part(scenery,"Finish stripe",(mx+offset*c+offz*s,.30,mz-offset*s+offz*c),
                             (1.99,.06,.99),(246,248,250) if (stripe+row)%2==0 else (12,15,22),yaw,
                             material=SMOOTH,collide=False)
            else:
                for side in (-1,1):
                    px, py, pz = at(side*17.5,0,0)
                    part(scenery,"Checkpoint post",(px,py+4.5,pz),(.8,9,.8),accent,yaw,material=NEON,collide=False)
                gx0, gy0, gz0 = at(0,0,0)
                part(scenery,"Checkpoint arch",(gx0,gy0+9.2,gz0),(36,.6,.8),accent,yaw,material=NEON,collide=False)

    # ---- theme dressing --------------------------------------------------------
    def pick_spot(gap, tries=40):
        for _ in range(tries):
            px, pz = rng.uniform(minx-margin+30,maxx+margin-30), rng.uniform(minz-margin+30,maxz+margin-30)
            if clear(px,pz,gap): return px, pz

    if harbor:
        palette = [(170,45,40),(40,90,150),(200,150,40),(50,120,80),(120,125,130),(210,100,40),(60,70,86)]
        for _ in range(38):
            spot = pick_spot(60)
            if not spot: continue
            px, pz = spot
            yaw = rng.choice([0,pi/2]) + rng.uniform(-.04,.04)
            width, levels = rng.randint(2,5), rng.randint(1,3)
            for k in range(width):
                shade = rng.choice(palette)
                for lvl in range(levels):
                    off = (k-(width-1)/2)*6.5
                    part(scenery,"Container",(px+off*cos(yaw),1.4+lvl*2.8,pz-off*sin(yaw)),(6.2,2.7,12.4),shade,yaw,
                         material=CORRODED)
        for _ in range(11):
            spot = pick_spot(75)
            if not spot: continue
            px, pz = spot
            w, d, h = rng.uniform(40,70), rng.uniform(26,42), rng.uniform(12,20)
            yaw = rng.choice([0,pi/2])
            part(scenery,"Warehouse",(px,h/2,pz),(w,h,d),(92,104,116),yaw,material=CORRODED)
            part(scenery,"Warehouse roof",(px,h+.4,pz),(w+1,.8,d+1),(52,58,66),yaw,material=METAL)
            part(scenery,"Warehouse light",(px,h*.72,pz),(w+.4,.5,d+.4),accent,yaw,material=NEON,collide=False)
        for _ in range(7):
            spot = pick_spot(80)
            if not spot: continue
            px, pz = spot
            yaw = rng.choice([0,pi/2])
            ca, sa = cos(yaw), sin(yaw)
            for lx in (-14,14):
                for lz in (-16,16):
                    part(scenery,"Crane leg",(px+lx*ca+lz*sa,20,pz-lx*sa+lz*ca),(2.6,40,2.6),(196,58,46),yaw,material=METAL)
            part(scenery,"Crane beam",(px,41.5,pz),(32,3.5,110),(196,58,46),yaw,material=METAL)
            part(scenery,"Crane cab",(px,37,pz-30*0),(8,6,10),(240,240,240),yaw,material=SMOOTH)
            top = part(scenery,"Crane beacon",(px,44.2,pz),(1.6,1.6,1.6),(255,40,40),yaw,material=NEON,collide=False)
            light(top,(255,60,60),1.5,40)
        for k in range(2):  # ships moored beyond the quay
            sx, sz = (minx-margin-70 if k == 0 else maxx+margin+70), rng.uniform(minz+100,maxz-100)
            part(scenery,"Ship hull",(sx,2,sz),(34,12,190),(34,44,60),0,material=METAL)
            part(scenery,"Ship deck",(sx,8.2,sz),(30,.6,184),(150,60,48),0,material=METAL)
            part(scenery,"Ship bridge",(sx,16,sz+62),(24,14,22),(232,235,238),0,material=SMOOTH)
            part(scenery,"Ship window strip",(sx,18,sz+51),(24.4,3,.4),(60,90,110),0,material=GLASS,collide=False)
            for cz2 in range(-70,40,14):
                part(scenery,"Ship container",(sx,11,sz+cz2),(10,5,12.4),rng.choice(palette),0,material=CORRODED)
    elif theme == "desert":
        reds = [(174,98,64),(190,115,72),(150,82,56),(204,138,88)]
        for _ in range(26):
            spot = pick_spot(110)
            if not spot: continue
            px, pz = spot
            w, yaw, y = rng.uniform(40,90), rng.uniform(0,pi), 0
            for tier in range(3):
                h = rng.uniform(14,34)
                part(scenery,"Mesa",(px,y+h/2,pz),(w*(1-.24*tier),h,w*(1-.24*tier)*rng.uniform(.8,1.1)),
                     rng.choice(reds),yaw,material=SANDSTONE)
                y += h
        for _ in range(26):  # giant mesas ringing the basin
            side = rng.randint(0,3)
            t = rng.uniform(0,1)
            if side < 2:
                px, pz = minx-margin+t*gw, (minz-margin+25 if side == 0 else maxz+margin-25)
            else:
                px, pz = (minx-margin+25 if side == 2 else maxx+margin-25), minz-margin+t*gd
            w, h = rng.uniform(90,170), rng.uniform(70,150)
            part(scenery,"Distant mesa",(px,h/2,pz),(w,h,w*rng.uniform(.8,1.2)),rng.choice(reds),rng.uniform(0,pi),
                 material=SANDSTONE)
        for _ in range(110):
            spot = pick_spot(34)
            if not spot: continue
            r = rng.uniform(2,8)
            part(scenery,"Boulder",(spot[0],r*.45,spot[1]),(r*2,r*1.3,r*1.7),rng.choice([(122,90,72),(140,104,80),(104,78,64)]),
                 rng.uniform(0,pi),material=ROCK,ball=True,pitch=rng.uniform(-.3,.3))
        for _ in range(60):
            spot = pick_spot(30)
            if not spot: continue
            px, pz = spot
            h = rng.uniform(8,15)
            green = (62,108,60)
            part(scenery,"Cactus",(px,h/2,pz),(1.9,h,1.9),green,material=GRASS)
            for side in (-1,1):
                if rng.random() < .75:
                    ah = rng.uniform(.4,.7)*h
                    part(scenery,"Cactus arm",(px+side*2.2,ah,pz),(2.6,1.4,1.4),green,material=GRASS,collide=False)
                    part(scenery,"Cactus arm tip",(px+side*3.3,ah+2.6,pz),(1.4,4.4,1.4),green,material=GRASS,collide=False)
        for _ in range(14):  # glowing ember vents
            spot = pick_spot(40)
            if not spot: continue
            vent = part(scenery,"Ember vent",(spot[0],.4,spot[1]),(7,.8,7),(255,110,40),material=NEON,collide=False)
            light(vent,(255,120,50),2.6,55)
            part(scenery,"Vent rim",(spot[0],.3,spot[1]),(11,.6,11),(60,38,32),material=ROCK,collide=False)

    if theme == "city":
        neon = [(255,64,200),(74,239,224),(255,214,90),(140,110,255)]
        placed = []
        for _ in range(240):
            spot = pick_spot(66)
            if not spot: continue
            px, pz = spot
            w, d = rng.uniform(26,58), rng.uniform(26,58)
            rad = max(w,d)*.75
            if any((px-qx)**2+(pz-qz)**2 < (qr+rad)**2 for qx,qz,qr in placed): continue
            placed.append((px,pz,rad))
            h = rng.uniform(40,90) if rng.random() < .5 else rng.uniform(90,260)
            tone = rng.choice([(34,38,48),(44,48,60),(26,30,40),(54,58,70)])
            glow = rng.choice(neon)
            part(scenery,"Building",(px,h/2,pz),(w,h,d),tone,material=CONCRETE)
            for y in range(12,int(h)-4,20):
                part(scenery,"Window band",(px,y,pz),(w+.3,1.1,d+.3),glow if (y//20)%2 else (255,236,190),
                     material=NEON,collide=False)
            if h > 120:
                part(scenery,"Antenna",(px,h+14,pz),(.8,28,.8),(70,70,76),material=METAL,collide=False)
                beacon = part(scenery,"Beacon",(px,h+28,pz),(1.6,1.6,1.6),(255,40,40),material=NEON,collide=False)
                light(beacon,(255,60,60),1.5,40)
        words = ["NEON CITY","DRIFT","LIVE","RACE NIGHT","OPEN 24H","2099"]
        for k in range(16):
            spot = pick_spot(60)
            if not spot: continue
            px, pz = spot
            col = rng.choice(neon)
            part(scenery,"Billboard post",(px,16,pz),(2,32,2),(50,54,64),material=METAL,collide=False)
            sign(scenery,"Billboard",(px,38,pz),(34,10,1.2),rng.choice(words),col,rng.uniform(0,tau))
    elif theme == "snow":
        pine_snow = (238,244,250)
        for _ in range(420):
            spot = pick_spot(36)
            if not spot: continue
            px, pz = spot
            h = rng.uniform(16,34)
            part(scenery,"Trunk",(px,h*.2,pz),(1.8,h*.4,1.8),(78,56,40),collide=False)
            for tier in range(4):
                w = (h*.55)*(1-tier*.22)
                tint = (26+rng.randint(0,10),66+rng.randint(0,14),48+rng.randint(0,8))
                part(scenery,"Pine foliage",(px,h*.35+tier*h*.17,pz),(w,h*.2,w),tint,rng.uniform(0,pi),
                     material=GRASS,collide=False)
                part(scenery,"Pine snow",(px,h*.35+tier*h*.17+h*.1,pz),(w*.8,h*.05,w*.8),pine_snow,rng.uniform(0,pi),
                     material=SNOW,collide=False)
        for _ in range(60):
            spot = pick_spot(32)
            if not spot: continue
            r = rng.uniform(2,7)
            part(scenery,"Boulder",(spot[0],r*.4,spot[1]),(r*2,r*1.2,r*1.6),(110,114,122),rng.uniform(0,pi),
                 material=ROCK,ball=True)
            part(scenery,"Boulder snow",(spot[0],r*.8,spot[1]),(r*1.5,r*.5,r*1.2),pine_snow,rng.uniform(0,pi),
                 material=SNOW,ball=True,collide=False)
        for _ in range(26):
            spot = pick_spot(30)
            if not spot: continue
            part(scenery,"Ice patch",(spot[0],.15,spot[1]),(rng.uniform(25,60),.3,rng.uniform(25,60)),(160,205,232),
                 rng.uniform(0,pi),material=1536,collide=False,reflectance=.45,transparency=.1)
        for _ in range(9):
            spot = pick_spot(60)
            if not spot: continue
            px, pz = spot
            yaw = rng.uniform(0,tau)
            part(scenery,"Cabin",(px,4,pz),(16,8,12),(94,66,46),yaw,material=528)
            part(scenery,"Cabin roof",(px,9,pz),(19,2,15),(236,240,246),yaw,material=SNOW)
            win = part(scenery,"Cabin window",(px+cos(yaw)*0,4.5,pz),(6,3,12.3),(255,190,100),yaw,material=NEON,collide=False)
            light(win,(255,180,90),2,45)
        for _ in range(26):
            ang = rng.uniform(0,tau)
            rx, rz = (maxx-minx)/2+margin-30, (maxz-minz)/2+margin-30
            px, pz = gx+cos(ang)*rx*1.1, gz+sin(ang)*rz*1.1
            base, y, height = rng.uniform(150,260), 0, rng.uniform(160,320)
            for t in range(6):
                th = height/6
                w = base*(1-t/6*.92)
                part(scenery,"Peak",(px,y+th/2,pz),(w,th+2,w*.9),(236,240,246) if t >= 4 else (96+t*5,98+t*5,106+t*5),
                     rng.uniform(0,pi) if t == 0 else 0,material=SNOW if t >= 4 else ROCK,collide=False)
                y += th

    print(f"  {name}: length {total:.0f} studs, {n} road pieces, {gate_count} checkpoints, time limit {limit}s, {spec['laps']} laps")

print("Building tracks:")
for index, spec in enumerate(layouts):
    build_track(index, spec)

# ---- Lighting: Future tech, atmosphere, post effects --------------------------
lighting = item(doc,"Lighting","Lighting",("token","Technology",4),("float","ClockTime",23.4),
                ("float","Brightness",1.1),("float","GeographicLatitude",38),
                ("Color3","Ambient",c3((20,24,36))),("Color3","OutdoorAmbient",c3((34,40,60))),
                ("float","EnvironmentDiffuseScale",.6),("float","EnvironmentSpecularScale",1),
                ("float","ExposureCompensation",.35),("float","ShadowSoftness",.25),("bool","GlobalShadows","true"),
                ("Color3","ColorShift_Top",c3((120,140,190))))
item(lighting,"Atmosphere","Atmosphere",("float","Density",.55),("float","Offset",0),
     ("Color3","Color",c3((58,64,80))),("Color3","Decay",c3((26,30,42))),
     ("float","Glare",0),("float","Haze",2.8))
item(lighting,"Sky","Sky",("float","SunAngularSize",8),("float","MoonAngularSize",14),
     ("int","StarCount",4000),("bool","CelestialBodiesShown","true"))
item(lighting,"BloomEffect","Bloom",("float","Intensity",.7),("float","Size",30),("float","Threshold",.85))
item(lighting,"ColorCorrectionEffect","ColorCorrection",("float","Brightness",-.02),("float","Contrast",.18),
     ("float","Saturation",-.18),("Color3","TintColor",c3((205,218,245))))
replicated = item(doc,"ReplicatedStorage","ReplicatedStorage")
item(replicated,"RemoteEvent","Circuit")
item(replicated,"RemoteEvent","Meta")
item(replicated,"ModuleScript","Shop",("ProtectedString","Source",(directory/"Shop.luau").read_text(encoding="utf-8-sig")))
first = item(doc,"ReplicatedFirst","ReplicatedFirst")
item(first,"LocalScript","Loading",("ProtectedString","Source",(directory/"Loading.luau").read_text(encoding="utf-8-sig")))
item(replicated,"ModuleScript","Garage",("ProtectedString","Source",'''return {
    {name = "Vortex GT", style = "Top speed", speed = 93, accel = 42, turn = 1.9, height = 1.05, color = Color3.fromRGB(255, 92, 82)},
    {name = "Apex R", style = "Acceleration", speed = 78, accel = 62, turn = 2.2, height = 1.45, color = Color3.fromRGB(73, 224, 243)},
    {name = "Drift Fox", style = "Cornering", speed = 72, accel = 51, turn = 2.85, height = 1.3, color = Color3.fromRGB(255, 189, 79)},
    {name = "Titan 4x4", style = "Off-road truck", kind = "truck", speed = 70, accel = 55, turn = 2.1, height = 1.7, lift = .9, wheel = 1.4, color = Color3.fromRGB(86, 140, 78)},
    {name = "Bolt Hyper", style = "Hypercar", kind = "hyper", speed = 102, accel = 36, turn = 1.6, height = .8, lift = -.1, wheel = .95, color = Color3.fromRGB(150, 96, 255)},
    {name = "Brute V8", style = "Muscle car", kind = "muscle", speed = 88, accel = 52, turn = 1.65, height = 1.1, lift = .1, wheel = 1.1, color = Color3.fromRGB(28, 44, 96)},
    {name = "Pebble Rally", style = "Rally hatch", kind = "rally", speed = 76, accel = 58, turn = 2.7, height = 1.5, lift = .3, wheel = 1.1, color = Color3.fromRGB(240, 240, 244)},
}'''))
server = item(doc,"ServerScriptService","ServerScriptService")
item(server,"Script","RaceServer",("ProtectedString","Source",(directory/"RaceServer.luau").read_text(encoding="utf-8-sig")))
starter = item(doc,"StarterPlayer","StarterPlayer")
scripts = item(starter,"StarterPlayerScripts","StarterPlayerScripts")
item(server,"ModuleScript","Avatar",("ProtectedString","Source",(directory/"Avatar.luau").read_text(encoding="utf-8-sig")))
item(server,"ModuleScript","Stats",("ProtectedString","Source",(directory/"Stats.luau").read_text(encoding="utf-8-sig")))
item(scripts,"LocalScript","Weather",("ProtectedString","Source",(directory/"Weather.luau").read_text(encoding="utf-8-sig")))
for extra in ("Audio","Cinematics","Ghost","MenuUI"):
    item(scripts,"LocalScript",extra,("ProtectedString","Source",(directory/f"{extra}.luau").read_text(encoding="utf-8-sig")))
item(scripts,"LocalScript","RaceClient",("ProtectedString","Source",(directory/"RaceClient.luau").read_text(encoding="utf-8-sig")))
ET.indent(doc)
out = directory/"Midnight Circuit.rbxlx"
ET.ElementTree(doc).write(out,encoding="utf-8",xml_declaration=True)
verified = ET.parse(out)
print(f"{out} | {len(verified.findall('.//Item'))} instances")
