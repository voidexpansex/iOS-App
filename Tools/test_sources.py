"""Tests of the actual C decoder and archived provider contracts. No secrets required."""
from pathlib import Path
from radar import np,read,xy
import datetime as dt
import json,tempfile,unittest

root=Path(__file__).resolve().parents[1]/'Samples'
class TestInputs(unittest.TestCase):
    def test_point_fixture(self):
        d=json.loads((root/'OpenMeteo.json').read_text())
        h=d['hourly']
        self.assertEqual(d['utc_offset_seconds'],28800)
        self.assertEqual(d['hourly_units']['visibility'],'m')
        self.assertEqual(d['hourly_units']['pressure_msl'],'hPa')
        self.assertEqual(d['hourly_units']['precipitation'],'mm')
        self.assertEqual(h['time'][0],1798387200)
        self.assertTrue(all(len(a)==192 for a in h.values()))
        self.assertTrue((np.diff(h['time'])==3600).all())
        self.assertTrue(all(0<=v<=100 for v in h['precipitation_probability'] if v is not None))
    def test_archive(self):
        z=np.load(root/'CWA-20261229.npz',allow_pickle=False)
        self.assertEqual(z['fields'].shape,(12,280,200))
        self.assertTrue((np.diff(z['times'])==10).all())
        self.assertTrue(((z['issued']-z['times'])>=0).all())
        self.assertEqual(z['step'],.0125)
        self.assertTrue(np.array_equal(z['origin'],[119.75,22.0625]))
    def test_model(self):
        z=json.loads((root/'IFS-20261229.json').read_text())
        self.assertEqual(z['unit'],'mm/h')
        self.assertEqual(z['nx']*z['ny'],625)
        self.assertEqual(z['issue'],int(dt.datetime(2026,12,29,tzinfo=dt.timezone.utc).timestamp()/60))
        self.assertEqual(len(z['frames']),28)
        for i,b in enumerate(z['frames']):
            self.assertEqual(len(b['rate']),625)
            self.assertEqual(b['start'],z['issue']+180*i)
            self.assertEqual(b['end'],b['start']+180)
            self.assertTrue(all(0<=a<=600 for a in b['rate']))
    def test_causal_split(self):
        z=np.load(root/'CWA-20261229.npz',allow_pickle=False)
        for t in z['issued'][5:-1]+1:
            self.assertTrue(np.all(z['times'][z['issued']<t]<t))
    def test_parser(self):
        header="""<dataid>O-A0059-001</dataid><Reflectivity>dBZ</Reflectivity>
TWD67 先由西向東、再由南往北 -999 -99，
<GridDimensionX>2</GridDimensionX><GridDimensionY>2</GridDimensionY>
<StartPointLongitude>120</StartPointLongitude><StartPointLatitude>23</StartPointLatitude>
<GridResolution>0.0125</GridResolution><DateTime>2026-12-29T18:10:00+08:00</DateTime>
<sent>2026-12-29T18:16:00+08:00</sent><content>0,15,-99,-999</content>"""
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'in.xml'
            path.write_text(header)
            g,a=read(path)
            self.assertEqual(g.issued-g.valid,6)
            self.assertTrue(np.array_equal(a,[[0,15],[-99,-999]]))
            self.assertTrue(all(v>=0 for v in xy(g,120.01,23.0)))
            for src,dst in [('dBZ','mm'),('TWD67','TWD97'),('0.0125','0.1'),('0,15','NaN,0'),('0,15','0'),('18:16','17:56'),('0,15','0,15,1'),('0,15','0,95.5')]:
                with self.subTest(src=src,dst=dst):
                    path.write_text(header.replace(src,dst))
                    with self.assertRaises(ValueError):read(path)

if __name__=='__main__':unittest.main()
