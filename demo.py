"""Render the 20-second SpareBeams demo on macOS with Pillow, NumPy and FFmpeg."""
from PIL import Image, ImageDraw, ImageFont, ImageColor
from functools import lru_cache
import numpy as np, math, subprocess, sys
W,H=1280,720
fps=24
@lru_cache(None)
def font(size,face):
    return ImageFont.truetype('/System/Library/Fonts/Avenir Next.ttc',size,index=face)
def mix(a,b,u):
    return tuple(round(x+(y-x)*u) for x,y in zip(ImageColor.getrgb(a),ImageColor.getrgb(b)))
def ease(x):
    x=min(1,max(0,x))
    return x*x*(3-2*x)
def box(x,y,w,h,r,c,outline=None,width=1):
    d.rounded_rectangle((x,y,x+w,y+h),r,c,outline,width)
def oval(x,y,w,h,c):
    d.ellipse((x-w,y-h,x+w,y+h),c)
def line(coords,c,w=3):
    d.line(coords,c,w,joint='curve')
def txt(x,y,s,n,c,face=0,anchor='mm'):
    d.text((x,y),s,font=font(n,face),fill=c,anchor=anchor)
def star(x,y,r,c):
    d.polygon([(x+math.cos(i*math.pi/4)*r*(.29 if i%2 else 1),y+math.sin(i*math.pi/4)*r*(.29 if i%2 else 1)) for i in range(8)],c)
cream='#fff3db'; gold='#ffbc61'; ink='#191626'; violet='#ad99fa'
Y,X=np.mgrid[:H,:W]
glow=np.exp(-((X-640)/480)**2-((Y-409)/260)**2)
base=np.array([21,19,34])+glow[:,:,None]*np.array([31,26,50])
bright=glow[:,:,None]*np.array([125,70,18])
@lru_cache(40)
def bg(i):
    return Image.fromarray((base+bright*i/32).astype('uint8'))
def face(im,t,light,warm):
    x=640+round(4*math.sin(t*2)); y=465+round(2*math.sin(t*3))
    # Same complexion throughout. Reflected light adds a small warm tint.
    skin=tuple(round(c+light*warm*delta) for c,delta in zip(mix('#b96d51','#c07455',light),(5,3,-3)))
    hair='#2a1828'
    box(495,383,290,175,8,mix('#46405e','#70618c',light))
    for u in [513,730]:
        box(u,397,36,48,4,'#9f8bbb');box(u+4,401,28,40,1,'#47385e')
        oval(u+18,417,10,10,'#dbab89')
    oval(x,y+82,90,32,'#398597')
    box(x-19,y+20,38,44,14,skin)
    oval(x,y-13,54,55,hair)
    for a in [-1,1]:oval(x+45*a,y+5,9,13,skin)
    oval(x,y,45,53,skin)
    # A curved side shadow, brow shade and a small cast shadow under the chin.
    # The panels fill these in without changing the whole face's exposure.
    if light<1:
        yy,xx=np.mgrid[-54:66,-55:56]
        side=np.clip((xx-19+0.009*(yy+9)**2)/12,0,1)
        brow=np.clip((-yy-19+4*np.cos(xx/9))/10,0,1)
        chin=np.clip((60-yy)/5,0,1)*(yy>46)*((xx/45)**2+(yy/53)**2>1)
        shadow=np.maximum.reduce([side*.25,brow*.21,chin*.29])*(1-light)
        region=(x-55,y-54,x+56,y+66)
        pixels=np.array(im.crop(region))
        mask=(pixels==skin).all(axis=2)
        pixels[mask]=np.rint(pixels[mask]+shadow[mask,None]*(np.array([53,27,58])-pixels[mask]))
        im.paste(Image.fromarray(pixels),region)
    for ax,ay,r in [(-37,-37,17),(-21,-48,19),(0,-50,17),(17,-53,15),(32,-46,14),(43,-33,10)]:oval(x+ax,y+ay,r,r,hair)
    for a in [-1,1]:
        ex=x+19*a
        line([(ex-7,y-12),(ex+1,y-15),(ex+7,y-13)],hair,3)
        oval(ex,y,4,1 if t%3.7<.14 else 6,hair)
        if t%3.7>.14:oval(ex+1,y-2,1+light,1+light,cream)
        oval(ex+a*10,y+12,8,4,mix('#935047' if a>0 else '#ae5648','#b85b4a',light))
    line([(x,y+1),(x-4,y+11),(x+2,y+12)],'#853e34',2)
    d.arc((x-14,y+10,x+14,y+31),15,165,hair,3)
    box(598,533,84,21,10,ink)
    for i in range(3):oval(616+i*24,543,6,6,'#ff715f' if i==2 else cream)
def cursor(x,y,p):
    if p: d.ellipse((x-24*p,y-24*p,x+24*p,y+24*p),outline='#ff9250',width=3)
    pts=[(x+a,y+b) for a,b in [(0,0),(2,28),(9,21),(15,32),(21,29),(15,18),(26,17),(0,0)]]
    d.polygon(pts,ink);line(pts,'white',2)
def frame(t):
    global d
    def at(a,b=.45):return ease((t-a)/b)
    def pulse(a):return (t-a)*3 if 0<t-a<.32 else 0
    light=at(5.25,.65); warm=at(6.55,1.15)-.69*at(8.2,.95)
    im=bg(round(32*light)).copy();d=ImageDraw.Draw(im)
    for x,y,r in [(134,285,10),(1112,386,15),(1034,191,8),(199,476,6),(393,179,12),(871,164,6)]:
        star(x,y,r*(.82+.18*math.sin(3*t+x)),mix('#504469',gold,light))
    box(107,607,1066,15,7,'#9e6351');box(119,622,1042,9,4,'#563b44')
    for x in [365,640,915]:
        box(x-15,507,30,94,4,'#51495e');box(x-63,596,126,10,5,'#868094')
    for i,(x,y,w,h) in enumerate([(268,228,194,336),(481,171,318,188),(818,228,194,336),(481,369,318,203)]):
        box(x,y,w,h,15,'#10101b','#716980',2)
        if i==3:continue
        u=at(5.23+i*.13,.34)
        col=mix('#fff5df','#ffb96f',warm)
        box(x+10,y+10,w-20,h-20,7,mix('#29273e','#%02x%02x%02x'%col,u))
        if u<1 and not (i==1 and 2.65<t<5.6):
            for j in range(3): oval(x+25+12*j,y+26,3,3,mix(['#e47676',gold,'#86d8bf'][j],'#fff5df',u))
            for j in range(5 if i==1 else 11):
                box(x+25,y+48+j*22,(w-55)*(.5+.45*abs(math.sin(j*7+i))),7,3,mix('#645880','#fff5df',u))
    face(im,t,light,warm)
    # Desk objects
    box(547,588,186,16,5,'#b2a7b8')
    for j in range(12):box(554+j*14,590,10,5,2,'#6e627c')
    oval(1068,568,22,19,gold);oval(1068,568,14,12,ink);box(1031,538,37,65,9,gold)
    oval(1049,540,18,4,'#824f47')
    for j in [-1,0,1]:
        line([(196,563),(196+j*27,507+abs(j)*22)],'#7baf92',4)
        oval(196+j*27,508+abs(j)*22,12,22,'#72b69a' if j else '#9ed69e')
    box(166,555,60,49,10,'#cd7158');box(161,553,70,10,4,'#ffae77')
    if 2.65<t<5.6:
        box(509,177,262,181,14,ink,'#736783',2)
        txt(531,196,'Light up these displays',14,'#9d90b8',2,'lm')
        for j,s in enumerate(['Left','Top','Right','Main display']):
            yy=222+j*24;box(531,yy-8,16,16,4,violet if j<3 else '#494257')
            if j<3:line([(534,yy),(539,yy+4),(545,yy-4)],ink,2)
            txt(561,yy,s,16,cream,2,'lm')
        box(525,310,230,35,9,gold);txt(640,328,'Turn Lights On',17,ink)
        cursor(735-19*at(3.4,1.5),236+96*at(3.4,1.5),pulse(5.2))
    if 5.75<t<10.7:
        box(510,212,260,110,16,ink)
        txt(640,243,str(round((6200-1900*warm)/50)*50)+'K',28,cream)
        txt(534,245,'Warm',13,'#ffb36b',2,'lm');txt(746,245,'Cool',13,'#cfc8e6',2,'rm')
        for j in range(213):line([(534+j,279),(534+j,286)],mix('#ff9947','#fffef5',j/212),1)
        xx=534+212*(3500-1900*warm)/3800
        oval(xx,282,11,11,'white');oval(xx,282,7,7,'#8472cc')
        cursor(xx+2,287,0)
    if 11<t<14.95:
        x=283+round(60*(1-at(11)));y=268
        box(x,y,165,246,10,'#faf8ff','#70658c',2)
        txt(x+15,y+27,'Inbox',21,ink,0,'lm')
        for j in range(5):
            yy=y+61+j*38
            oval(x+23,yy,10,10,[violet,gold,'#89cbbb'][j%3])
            box(x+42,yy-8,83,6,3,'#4a405f');box(x+42,yy+4,100,5,2,'#c4bfd4')
        if t>13:cursor(382-48*at(13.3,1.3),409+126*at(13.3,1.3),pulse(14.75))
    if 14.95<=t<15.4:cursor(334,535,0)
    captions=[(0,'I spent the lighting budget on monitors.'),(2.5,'So I turned them into lights.'),(3.75,'Pick your spare screens.'),(5.85,'Dial in the warmth.'),(10.65,'Need your inbox?   Cmd + Tab'),(13.2,'Click the light to bring it forward.'),(16.4,'SpareBeams')]
    start,s=next((a,b) for a,b in reversed(captions) if t>=a)
    txt(640,87+round(12*(1-at(start,.28))),s,63 if start==16.4 else 48,cream)
    if t>=16.4:
        txt(640,141,'One less cord. $20 still in my pocket.',23,gold,2)
        txt(640,673,'Free for Mac  ·  Build from source',22,cream,2)
    else:
        txt(640,673,'SpareBeams',23,gold)
    return im
if __name__=='__main__':
    if 'preview' in sys.argv:
        sheet=Image.new('RGB',(1280,1080))
        for i,t in enumerate([1,4,8,12,14.6,19]):sheet.paste(frame(t).resize((640,360)),(i%2*640,i//2*360))
        sheet.save('proof.jpg',quality=92)
    else:
        p=subprocess.Popen(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','1280x720','-r','24','-i','-','-c:v','libx264','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart','SpareBeams.mp4'],stdin=subprocess.PIPE)
        for i in range(20*fps):p.stdin.write(frame(i/fps).tobytes())
        p.stdin.close()
        if p.wait(): raise SystemExit("Video encoding failed")
        subprocess.run(['ffmpeg','-loglevel','error','-y','-i','SpareBeams.mp4','-filter_complex',
            'fps=8,scale=768:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle',
            '-loop','0','SpareBeams.gif'],check=True)
