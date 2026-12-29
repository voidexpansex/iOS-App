import unittest
from radar import estimate, np, Header, xy

class RadarTests(unittest.TestCase):
    def setUp(self):
        self.t=np.arange(0,60,10)
        self.a=np.zeros((6,81,121),'f')
        for i in range(6):
            self.a[i,:,20+4*i:32+4*i]=34
    def run_case(self,**kw):
        return estimate(self.a,self.t,kw.pop('now',50),60,40,**kw)[0]

    def test_translation(self):
        rain=self.run_case()
        self.assertTrue(18<=np.argmax(rain>=.3)<=22)
        self.assertTrue(48<=np.where(rain>=.3)[0][-1]<=53)
    def test_two_bands(self):
        self.a+=np.roll(self.a,-19,axis=2)
        self.assertEqual(2,np.sum(np.diff((self.run_case()>=.3).astype(int))==1))
    def test_stationary(self):
        self.a[:]=30
        self.assertTrue((self.run_case()>1).all())
    def test_clear(self):
        self.a[:]=0
        self.assertTrue((self.run_case()==0).all())
    def test_missing(self):
        self.a[:]=-99
        with self.assertRaises(ValueError):self.run_case()
    def test_gap(self):
        with self.assertRaises(ValueError):estimate(self.a[1:],self.t[1:],50,60,40)
        self.t[:2]-=10
        self.assertGreater(self.run_case()[30],0)
    def test_stale(self):
        with self.assertRaises(ValueError):self.run_case(now=75)
    def test_latency(self):
        self.assertTrue(np.allclose(self.run_case(now=58)[:53],self.run_case()[8:61]))
    def test_duplicate(self):
        self.t[1]=0
        with self.assertRaises(ValueError):self.run_case()
    def test_bounds(self):
        with self.assertRaises(ValueError):estimate(self.a,self.t,50,-1,4)
    def test_coords(self):
        h=Header(921,881,115,18,.0125,0,0)
        self.assertTrue(all(b>a for a,b in zip(xy(h,120,23),xy(h,121,24))))
    def test_gauge(self):
        self.a[:]=32
        self.assertLess(self.run_case(gauge=0)[0],self.run_case(gauge=0,distance=40)[0])

if __name__=='__main__':unittest.main()
