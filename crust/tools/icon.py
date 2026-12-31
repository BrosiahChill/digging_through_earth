from PIL import Image,ImageDraw
from pathlib import Path
a=Image.new('RGBA',(32,32));d=ImageDraw.Draw(a)
d.rounded_rectangle((0,0,31,31),5,fill='#181931',outline='#f8bd50',width=2)
d.line((7,25,21,11),'#884534',5);d.line((7,24,21,10),'#ffb643',3)
d.polygon([(6,6),(15,5),(22,8),(27,16),(26,22),(22,16),(15,10)],fill='#3c8b9a');d.line([(6,6),(15,5),(22,8),(27,16)],'#c5fdff',2)
a.resize((128,128),Image.Resampling.NEAREST).save(Path(__file__).resolve().parents[1]/'art/icon.png')
