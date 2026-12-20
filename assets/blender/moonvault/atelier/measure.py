"""Export the bind pose baked by Godot. Run fitting.gd with all roles before this."""
import sys
from pathlib import Path
import json
src=Path(sys.argv[1])
data=json.loads(src.read_text("utf8"))
result={}
for k in sorted(data,key=lambda n:int(n[1:])):
    d=data[k];key='drac' if d['key'].startswith('drac_') else d['key']
    result[key]=dict(skeleton=d['skeleton'],src=d['src'],bones=d['bones'],
        joints={b:list(map(lambda x:round(x,7),d['rest'][b][-1])) for b in d['bones']})
target=Path(__file__).with_name('rigs.json')
target.write_text(json.dumps(result,ensure_ascii=False,indent=1),encoding="utf8")
print(target.name,len(result))
