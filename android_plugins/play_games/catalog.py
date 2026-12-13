"""Generate a Play Games import for Toy Soldier Z. Requires Pillow.
Usage: python catalog.py OUTPUT_DIR [default-locale [enabled-locale ...]]
No locale arguments selects Spanish and all five other game languages.
"""
from pathlib import Path
import csv, io, json, math, re, sys, zipfile
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LOCALES = ['es-ES','en-US','fr-FR','de-DE','it-IT','pt-BR']
SOURCE = (ROOT/'scripts/expediente.gd').read_text(encoding='utf-8')
def table(key):
    return json.loads(re.search('const '+key+r' := (\[.*?\])\n',SOURCE,re.S)[1])

DESCRIPTIONS = [
    'Misiones distintas completadas|Different missions completed|Missions différentes terminées|Verschiedene abgeschlossene Missionen|Missioni diverse completate|Missões diferentes concluídas',
    'Estrellas de campaña reunidas|Campaign stars earned|Étoiles de campagne gagnées|Gesammelte Kampagnensterne|Stelle della campagna ottenute|Estrelas da campanha obtidas',
    'Jefes derrotados en victorias de campaña|Bosses defeated in campaign wins|Boss vaincus en missions réussies|Besiegte Bosse in gewonnenen Missionen|Boss sconfitti nelle missioni vinte|Chefes derrotados em missões vencidas',
    'Titanes derrotados en campaña|Titans defeated in the campaign|Titans vaincus en campagne|Besiegte Titanen in der Kampagne|Titani sconfitti nella campagna|Titãs derrotados na campanha',
    'Victorias a 10 golpes en boxeo libre|Free boxing wins with 10 hits|Victoires à 10 coups en boxe libre|Siege mit 10 Treffern im freien Boxen|Vittorie con 10 colpi nella boxe libera|Vitórias com 10 golpes no boxe livre',
    'Índice mínimo de identificación 3D sobre 1000|Minimum 3D identification score out of 1000|Score minimal en identification 3D sur 1000|Mindestpunktzahl bei der 3D-Identifizierung von 1000|Punteggio minimo in identificazione 3D su 1000|Pontuação mínima em identificação 3D de 1000',
    'Ascensos conseguidos|Promotions earned|Promotions obtenues|Erreichte Beförderungen|Promozioni ottenute|Promoções conquistadas',
    'Semanas con puntuación oficial|Weeks with an official score|Semaines avec un score officiel|Wochen mit offizieller Punktzahl|Settimane con punteggio ufficiale|Semanas com pontuação oficial',
]
BOARDS = [('weekly',7,10000999),('stars',1,None),('boss',2,None),('titan',3,None),('box',4,None),('best3d',5,1000)]
COLORS = ['#14896d','#db7935','#954d90','#5865ce','#cb405a','#1289ac','#426aac','#834bbd']

def icon(family, tier):
    im = Image.new('RGB',(1024,1024),'#111b36')
    pen = ImageDraw.Draw(im)
    silk = COLORS[family]
    metal = ['#e68d52','#c4d2ec','#ffca43','#ffdb71','#fff2bc'][tier]
    ink = '#18223e'
    def circle(x,y,r,c):
        pen.ellipse((x-r,y-r,x+r,y+r),fill=c)
    def star(x,y,r,c):
        pen.polygon([(x+math.sin(i*math.pi/5)*r*(.46 if i%2 else 1),
                      y-math.cos(i*math.pi/5)*r*(.46 if i%2 else 1)) for i in range(10)],fill=c)
    for x in range(-1024,1024,30):
        pen.line((x,0,x+1024,1024),fill='#1d2949',width=9)
    for x in (318,526):
        pen.rectangle((x,0,x+180,310),fill=silk)
        for dx in (16,147):
            pen.rectangle((x+dx,0,x+dx+16,265),fill=metal)
    for radius,color in [(410,'#0b1329'),(396,'#99521b'),(381,metal),(346,'#704022'),(336,metal),(310,ink),(297,silk)]:
        circle(512,547,radius,color)
    for angle in range(0,360,6):
        a = math.radians(angle)
        circle(512+359*math.cos(a),547+359*math.sin(a),6,'#a86633')
    c = '#fff6db'
    if family==0:
        pen.line((402,365,402,666),fill=c,width=30)
        pen.polygon([(415,373),(684,445),(415,535)],fill=c)
    elif family==1:
        star(512,508,184,c)
    elif family==2:
        for x in [404,620]:
            circle(x,411,61,c)
            circle(x,411,33,ink)
        circle(512,524,148,c)
        for x in [456,568]:
            circle(x,491,18,ink)
        circle(512,554,26,ink)
        pen.arc((466,541,558,613),0,180,fill=ink,width=11)
    elif family==3:
        pen.polygon([(337,414),(435,485),(512,358),(589,485),(687,414),(642,604),(382,604)],fill=c)
        pen.rectangle((382,623,642,650),fill=c)
        star(512,537,49,silk)
    elif family==4:
        pen.rounded_rectangle((392,359,648,580),77,fill=c)
        pen.rounded_rectangle((343,450,453,586),49,fill=c)
        pen.rounded_rectangle((411,574,627,655),20,fill=c)
        pen.line((416,590,626,590),fill=silk,width=18)
    elif family==5:
        for r,color in [(155,c),(122,silk),(88,c),(55,silk),(27,c)]:
            circle(512,510,r,color)
    elif family==6:
        for y in [367,461,555]:
            pen.line([(361,y),(512,y+77),(663,y)],fill=c,width=42,joint='curve')
    else:
        for x in [404,620]:
            circle(x,461,81,c)
            circle(x,461,56,silk)
        circle(512,461,115,c)
        pen.rectangle((397,369,627,461),fill=c)
        pen.rectangle((490,555,534,641),fill=c)
        pen.rounded_rectangle((416,616,608,657),15,fill=c)
        star(512,464,67,silk)
    for j in range(tier+1):
        a=(j-tier/2)*.42
        star(512+241*math.sin(a),547+241*math.cos(a),40,metal)
    buf=io.BytesIO()
    im.resize((512,512),Image.Resampling.LANCZOS).save(buf,'PNG')
    return buf.getvalue()

def encode(rows):
    out = io.StringIO()
    csv.writer(out).writerows(rows)
    return out.getvalue().encode('utf-8')

def generate(out, locales):
    order = [LOCALES.index(code) for code in locales]
    assert len(order)==len(set(order))
    out.mkdir(parents=True,exist_ok=True)
    with (ROOT/'idiomas/textos.csv').open(encoding='utf-8') as src:
        tr = {r[0]:r[1:] for r in csv.reader(src) if r}
    meta,loc,icons=[],[],[]
    titles = table('TITLES')
    goals = table('GOALS')
    with zipfile.ZipFile(out/'Toy-Soldier-Z-logros.zip','w',compression=8) as z:
        for k,key in enumerate(titles):
            for j,limit in enumerate(goals[k]):
                idx = 5*k+j
                suffix = ' '+['I','II','III','IV','V'][j]
                name = tr[key][order[0]]+suffix
                desc = [v+' · '+str(limit) for v in DESCRIPTIONS[k].split('|')]
                meta.append([name,desc[order[0]],'False','','Revealed',[5,10,15,25,40][j],idx+1])
                for i in order[1:]:
                    loc.append([name,tr[key][i]+suffix,desc[i],LOCALES[i]])
                filename = f'toy_{idx:02}.png'
                icons.append([name,filename])
                z.writestr(filename,icon(k,j))
        assert len(set(r[0] for r in meta))==40 and sum(r[5] for r in meta)<=1000
        for rows in [meta,loc,icons]:
            assert all(',' not in str(field) for row in rows for field in row)
        for key,rows in [('Metadata',meta),('Localizations',loc),('IconsMappings',icons)]:
            if rows:
                z.writestr('Achievements'+key+'.csv',encode(rows))
    boards = [['key','order','min','max','icon']+locales]
    for key,k,maximum in BOARDS:
        names=tr['Campeonato mundial' if key=='weekly' else titles[k]]
        filename='toy_'+key+'.png'
        (out/filename).write_bytes(icon(k,4))
        boards.append([key,'LARGER_IS_BETTER',0,maximum,filename]+[names[i] for i in order])
    (out/'marcadores.csv').write_bytes(encode(boards))

if __name__=='__main__':
    generate(Path(sys.argv[1]),sys.argv[2:] or LOCALES)
