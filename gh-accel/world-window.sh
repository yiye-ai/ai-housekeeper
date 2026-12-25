#!/usr/bin/env python3
# world-window.sh — 窗外景色缓存 world.json（HN 头条×3 / GitHub 周趋势×3 / Solidot×1）
import json,urllib.request,datetime,os
def get(u,t=6):
    try:
        with urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'Mozilla/5.0'}),timeout=t) as r: return r.read()
    except Exception: return b''
HOME=os.path.expanduser('~')
ids=get('https://hacker-news.firebaseio.com/v0/topstories.json')[:200].decode('utf-8','ignore').strip('[]').split(',')[:3]
hn=[]
for i in ids:
    d=get(f'https://hacker-news.firebaseio.com/v0/item/{i.strip()}.json')
    try: hn.append(json.loads(d).get('title','')[:60])
    except Exception: pass
gh=[]
try:
    for r in json.load(open(HOME+'/.local/state/gh-trending.json')).get('items',[])[:3]:
        gh.append(r.get('full_name') or r.get('name') or r.get('repo') or '')
except Exception: pass
so=''
try:
    fd=json.load(open(HOME+'/public/brief-raw.json'))['feeds']
    its=fd.get('Solidot 科技') or (next(iter(fd.values()),[]))
    so=its[0]['title'][:40] if its else ''
except Exception: pass
json.dump({'at':datetime.datetime.now().strftime('%m-%d %H:%M'),'hn':'；'.join(x for x in hn if x),'gh':'；'.join(x for x in gh if x),'solidot':so},
          open(HOME+'/.local/state/world.json','w'),ensure_ascii=False)
print('world ok')
