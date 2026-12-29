"""Offline replay. Truth is radar echo at the future valid time, never rain-gauge truth."""
from radar import read, estimate, xy, np, Path
import argparse, time, datetime, collections

def pack(files, dest):
    rows={}
    for file in files:
        h,a=read(file)
        assert (h.width,h.height,h.step,h.lon,h.lat)==(921,881,.0125,115,18)
        rows[h.valid]=(h.issued,a[325:605,380:580])
    times=sorted(rows)
    np.savez_compressed(dest,fields=np.array([rows[t][1] for t in times]),times=times,
                        issued=[rows[t][0] for t in times],origin=[119.75,22.0625],step=.0125)

def event(a,rising):
    for i in range(1,len(a)):
        if min(a[i-1:i+1])>=0 and (a[i-1]>=.3)!=rising and (a[i]>=.3)==rising:return i
    return None

def replay(file):
    data=np.load(file,allow_pickle=False)
    frames,times,issued=(data[k] for k in ['fields','times','issued'])
    assert (np.diff(times)>0).all() and (issued>=times).all()
    def date(t):return datetime.datetime.fromtimestamp(int(t)*60,datetime.timezone(datetime.timedelta(hours=8))).isoformat()
    print('檔案',Path(file).name,len(times),date(times[0]),date(times[-1]))
    print('預報範圍以發布後下一整分鐘為起點，對照未來同格 3×3 中位數。')
    total=collections.Counter()
    start=time.monotonic()
    # fixed spatial lattice selected independently of future observations
    points=[(63,162),(79,170),(95,117),(110,92),(128,214),(120,180),(136,170),(150,200),(129,133),(65,73),(100,60),(140,220)]
    for mode in [0,1,2]:
        stats=np.zeros((3,5),dtype=int)
        errors=[[],[]]
        for k in range(5,len(times)-1):
            now=int(issued[k])+1
            past=np.where((times<=times[k])&(issued<now))[0][-12:]
            if len(past)<6:continue
            target=np.where((times>=now)&(times<=now+60))[0]
            for x,y in points:
                try: rates,m=estimate(frames[past],times[past],now,x,y,mode)
                except ValueError:total[mode]+=1;continue
                truth=[];pred=[]
                for j in target:
                    dt=times[j]-now
                    box=frames[j,y-1:y+2,x-1:x+2]
                    box=box[box>-99]
                    bucket=stats[min(2,dt//20)]
                    if len(box)<3 or rates[dt]<0:
                        bucket[4]+=1;truth.append(-1);pred.append(-1);continue
                    a,b=np.median(box)>=10*np.log10(200*.3**1.6), rates[dt]>=.3
                    truth.append(int(a));pred.append(int(b))
                    bucket[0]+=1;bucket[1]+=int(a and b);bucket[2]+=int(a and not b);bucket[3]+=int(b and not a)
                for n in [0,1]:
                    u,v=event(truth,n==0),event(pred,n==0)
                    if u is not None and v is not None:errors[n].append(abs(int(times[target[u]]-times[target[v]])))
        print(['持續現況','固定平移','局部外推'][mode],'無解起報',total[mode])
        for i,b in enumerate(stats):print(f'{20*i:02d}–{20*i+19+(i==2):02d} 分  N 命中 漏報 誤報 排除',*b)
        for n,e in enumerate(errors):print(['起雨','停雨'][n],'配對數',len(e),'MAE 分',np.mean(e) if e else '無法計算')
    print('用時秒',round(time.monotonic()-start,2))

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument("archive")
    p.add_argument("--xml",nargs='+')
    a=p.parse_args()
    if a.xml:pack(a.xml,a.archive)
    replay(a.archive)
