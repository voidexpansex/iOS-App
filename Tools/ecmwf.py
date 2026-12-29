"""Retrieve IFS open data precipitation only, crop Taiwan, difference cumulative fields."""
import argparse, datetime as dt, json, subprocess, tempfile
from pathlib import Path
import numpy as np
import eccodes as grib

def download(cycle,h,tmp):
    prefix=cycle.strftime('https://data.ecmwf.int/forecasts/%Y%m%d/%Hz/ifs/0p25/oper/%Y%m%d%H0000')+f'-{h}h-oper-fc'
    args=['curl','--proto','=https','--max-time','35','--retry','2','-fsSL']
    index=subprocess.check_output(args+[prefix+'.index']).splitlines()
    hits=[m for m in map(json.loads,index) if m.get('param')=='tp' and m['levtype']=='sfc' and int(m['step'])==h]
    if len(hits)!=1:raise ValueError('Expected one deterministic total precipitation field')
    pos,length=hits[0]['_offset'],hits[0]['_length']
    subprocess.run(args+['--max-filesize','3000000','-r',f'{pos}-{pos+length-1}',prefix+'.grib2','-o',str(tmp)],check=True)
    if tmp.stat().st_size!=length:raise ValueError('Missing or incorrect Range response')

def crop(file,cycle,h):
    with open(file,'rb') as f:
        g=grib.codes_grib_new_from_file(f)
        if g is None:raise ValueError('Missing GRIB')
        try:
            for key,expected in [('shortName','tp'),('units','m'),('dataDate',int(cycle.strftime('%Y%m%d'))),
                                 ('dataTime',cycle.hour*100),('stepUnits',1),('startStep',0),('endStep',h),
                                 ('stepType','accum'),('gridType','regular_ll')]:
                val=grib.codes_get(g,key)
                if val!=expected:raise ValueError((key,val,expected))
            x=grib.codes_get_array(g,'longitudes')
            y=grib.codes_get_array(g,'latitudes')
            a=grib.codes_get_values(g)
            select=(x>=118)&(x<=124)&(y>=21)&(y<=27)
            xx,yy,z=x[select],y[select],a[select]
            if len(z)!=625 or np.any(~np.isfinite(z)) or z.min()<0 or z.max()>5:raise ValueError('Coverage or accumulated depth invalid')
            order=np.lexsort((xx,yy))
            if not np.allclose(xx[order],np.tile(np.arange(118,124.1,.25),25)) or not np.allclose(yy[order],np.repeat(np.arange(21,27.1,.25),25)):raise ValueError('Wrong grid')
            return z[order]*1000
        finally:grib.codes_release(g)

def make(cycle,stop,out):
    prev=np.zeros(625)
    epoch=int(cycle.timestamp()/60)
    doc=dict(source="ECMWF Open Data",unit="mm/h",issue=epoch,west=118,south=21,step=0.25,nx=25,ny=25,
             attribution="ECMWF IFS open data (CC BY 4.0), cropped and converted by Mist. https://www.ecmwf.int/en/forecasts/datasets/open-data",frames=[])
    with tempfile.TemporaryDirectory() as directory:
        tmp=Path(directory)/'tp.grib2'
        for h in range(3,stop+1,3):
            download(cycle,h,tmp)
            total=crop(tmp,cycle,h)
            # Small negative differences can arise from GRIB packing.
            if (total-prev).min() < -0.2:raise ValueError('Unexpected accumulation reset')
            rate=np.maximum(total-prev,0)/3
            doc['frames'].append(dict(start=epoch+60*(h-3),end=epoch+60*h,rate=rate.round(4).tolist()))
            prev=total
            print(h,round(rate.max(),3),flush=True)
    Path(out).write_text(json.dumps(doc,allow_nan=False,separators=(',',':'))+'\n')
if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('cycle',help='YYYYMMDDHH UTC, 00 or 12 cycle')
    parser.add_argument('out')
    parser.add_argument('--hours',type=int,default=84,choices=range(3,85,3))
    args=parser.parse_args()
    make(dt.datetime.strptime(args.cycle,'%Y%m%d%H').replace(tzinfo=dt.timezone.utc),args.hours,args.out)
