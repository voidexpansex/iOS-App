"""Build and call the very same C engine as the iOS target."""
import ctypes as c
from pathlib import Path
import subprocess, tempfile
import numpy as np
root = Path(__file__).resolve().parents[1]
tmp = tempfile.TemporaryDirectory()
lib = Path(tmp.name)/"mist.so"
subprocess.run(["cc","-std=c11","-O3","-Wall","-Wextra","-shared","-fPIC",str(root/"Engine/MistRadar.c"),"-lm","-o",str(lib)],check=True)
api = c.CDLL(str(lib))
D,I,L,F,P = c.c_double,c.c_int,c.c_int64,c.c_float,c.c_void_p

class Header(c.Structure):
    _fields_ = list(zip("width height lon lat step valid issued".split(),[I,I,D,D,D,L,L]))

class Motion(c.Structure):
    _fields_ = list(zip("vx vy trend scatter pairs".split(),[F,F,F,F,I]))

api.mist_predict.argtypes=[P,I,I,P,I,L,D,D,I,D,D,D,I,P,P,I]
api.mist_decode.argtypes=[c.c_char_p,P,P,I]
api.mist_xy.argtypes=[Header,D,D,P,P]

def read(file):
    info = Header()
    a = np.empty(1024*1024,dtype='f')
    n = api.mist_decode(Path(file).read_bytes(),c.byref(info),a.ctypes.data,len(a))
    if n < 0: raise ValueError((file,n))
    return info, a[:n].reshape(info.height,info.width)

def xy(info,lon,lat):
    x,y=D(),D()
    if not api.mist_xy(info,lon,lat,c.byref(x),c.byref(y)): raise ValueError("outside grid")
    return x.value,y.value

def estimate(frames,times,now,x,y,mode=2,gauge=-1,distance=0,elevation=0,age=0):
    a = np.ascontiguousarray(frames,dtype='f')
    t = np.ascontiguousarray(times,dtype='int64')
    n,h,w=a.shape
    assert n==len(t)
    m = Motion()
    out = np.empty(121,dtype='f')
    code=api.mist_predict(a.ctypes.data,w,h,t.ctypes.data,n,now,x,y,mode,gauge,distance,elevation,age,c.byref(m),out.ctypes.data,len(out))
    if code: raise ValueError(code)
    return out,m
