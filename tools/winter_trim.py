"""Build the original Winter Veil tracker border. Run from the addon root."""
from PIL import Image, ImageDraw, ImageFilter
from random import Random
from math import sin,cos,pi
rng=Random(62)
im=Image.new("RGBA",(1024,64))
d=ImageDraw.Draw(im)
def y(x):
    return 17+8*sin(x*pi/170)**2
for i in range(-1,103):
    x=i*10
    for side in (-1,1):
        for j in range(13):
            a=side*rng.uniform(.25,1.12)
            r=rng.uniform(8,21)
            tip=(x+cos(a)*r,y(x)+sin(a)*r)
            d.line((x,y(x),*tip),rng.choice(["#032a25","#0b4333","#166045","#317752","#092b21"]),rng.randint(2,4))
            if side<0 and j%2==0:
                d.line((x+4,y(x)-3,*tip),"#96c9a8",1)
for x in range(1024):
    d.point((x,y(x)+4),"#c99239")
glow=Image.new("RGBA",im.size)
g=ImageDraw.Draw(glow)
for i,x in enumerate(range(20,1024,41)):
    cy=y(x)+7
    if i%3==0:
        d.line((x,cy-7,x,cy+3),"#efc671",3)
        cy+=9
        red=i%2==0
        for r,c in [(10,"#261919"),(9,"#8d1221" if red else "#af541a"),(7,"#da2030" if red else "#f2a42b"),(5,"#f94c41" if red else "#ffe26e")]:
            u=x-(10-r)*.45
            v=cy-(10-r)*.45
            d.ellipse((u-r,v-r,u+r,v+r),c)
        d.ellipse((x-5,cy-6,x-2,cy-3),"#fffee3")
    else:
        g.ellipse((x-10,cy-10,x+10,cy+10),"#ffab27db")
        d.ellipse((x-4,cy-4,x+4,cy+4),"#ffcf55")
        d.ellipse((x-2,cy-3,x+2,cy+2),"#fffbd9")
im=Image.alpha_composite(im,glow.filter(ImageFilter.GaussianBlur(6)))
im.save("WinterTrim.tga")
gift=Image.new("RGBA",(128,128))
d=ImageDraw.Draw(gift)
for x,flip in [(24,1),(104,-1)]:
    d.ellipse((x-17,8,x+17,42),"#a95d19")
    d.ellipse((x-13,11,x+13,36),"#ffe18b")
    d.ellipse((x-8,17,x+8,33),"#6d3113")
    d.polygon([(x,35),(64,22),(64,43)],"#f4bc45")
for rect,color in [((12,46,116,119),"#691322"),((16,50,112,114),"#bf1c2a"),((17,62,107,110),"#e42c32"),((5,36,123,60),"#931025"),((6,34,121,53),"#fe4943"),((8,34,121,38),"#ff9180"),((51,32,77,117),"#b45f12"),((53,33,73,114),"#ffd14b"),((54,34,59,114),"#fff79d")]:
    d.rectangle(rect,color)
gift.resize((64,64),Image.Resampling.LANCZOS).save("WinterGift.tga")

# Frosted forest backdrop for the equipment and NPC portrait.
sky=Image.new("RGBA",(256,512))
d=ImageDraw.Draw(sky)
for j in range(512):
    t=j/512
    d.line((0,j,255,j), (10+int(35*t),24+int(90*t),42+int(85*t)))
for level in range(3):
    for x in range(-10,290,27+level*14):
        bottom=390+level*55
        top=bottom-rng.randint(80,240)
        for k in range(6):
            w=(k+2)*(3+level)
            h=top+k*(bottom-top)//6
            d.polygon([(x,h),(x-w,h+57),(x+w,h+57)],["#275064","#163747","#09252f"][level])
            d.line((x-w,h+57,x,h,x+w,h+57),"#80b3b8",2)
for i in range(155):
    x=rng.randrange(256);j=rng.randrange(512);r=rng.choice([1,1,2,3])
    d.ellipse((x-r,j-r,x+r,j+r),rng.choice(["#d5faff","#91b7ce","#fff2ca"]))
for x,j in [(33,105),(211,157),(60,220),(190,83)]:
    for k in range(6):
        a=k*pi/3
        d.line((x,j,x+13*cos(a),j+13*sin(a)),"#caf5ff",2)
# WinterForest.tga is now standalone painted artwork. Preserve the seed sequence above.

# Repeat the tile vertically so scrolling stays within the texture bounds.
tile=Image.new("RGBA",(256,256))
d=ImageDraw.Draw(tile)
for i in range(52):
    x=rng.randint(10,245)
    y0=rng.randint(10,245)
    if i<9:
        for j in range(6):
            a=j*pi/3
            def arm(r): return x+r*cos(a),y0+r*sin(a)
            d.line((arm(0),arm(8)),(234,250,255,245),2)
            for sign in [-1,1]:
                u,v=arm(4)
                d.line(((u,v),(u+3*cos(a+sign*.85),v+3*sin(a+sign*.85))),"#ffffff",1)
    else:
        r=rng.choice([1,2,2,3])
        d.ellipse((x-r,y0-r,x+r,y0+r),(221,246,255,rng.randint(145,245)))
snow=Image.new("RGBA",(256,512))
for top in (0,256): snow.paste(tile,(0,top))
snow.save("WinterSnow.tga")
