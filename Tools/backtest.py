"""Offline replay. Truth is radar echo at the future valid time, never rain-gauge truth."""
from radar import read, estimate, np, Path
import argparse, datetime

def pack(files, dest):
    rows={}
    for file in files:
        h,a=read(file)
        assert (h.width,h.height,h.step,h.lon,h.lat)==(921,881,.0125,115,18)
        rows[h.valid]=(h.issued,a[325:605,380:580])
    times=sorted(rows)
    np.savez_compressed(dest,fields=np.array([rows[t][1] for t in times]),times=times,
                        issued=[rows[t][0] for t in times],origin=[119.75,22.0625],step=.0125)


NAMES = ('持續現況', '固定平移', '局部外推')
THRESHOLD = 0.3
DBZ = 10*np.log10(200*THRESHOLD**1.6)


def truth_at(frame, x, y):
    box = frame[y-1:y+2, x-1:x+2]
    box = box[np.isfinite(box) & (box > -99)]
    return bool(np.median(box) >= DBZ) if len(box) >= 3 else None


def wet(rate):
    return bool(rate >= THRESHOLD) if np.isfinite(rate) and rate >= 0 else None


class Score:
    def __init__(self):
        self.bins = np.zeros((3, 5), dtype=int)
        self.errors = [[], []]

    def add(self, minutes, observations, forecasts):
        previous = None
        observed, predicted = {}, {}
        for lead, actual, forecast in zip(minutes, observations, forecasts, strict=True):
            if not 0 <= lead <= 60:
                raise ValueError("lead outside 0...60")
            bucket = self.bins[min(2, lead//20)]
            if actual is None or forecast is None:
                bucket[4] += 1
                previous = None
                continue
            bucket[:4] += [1, actual and forecast, actual and not forecast, forecast and not actual]
            # Pair only first transitions of the same kind within a continuous segment.
            if previous is None or lead - previous[0] != 10:
                observed, predicted = {}, {}
            else:
                if previous[1] != actual:
                    observed.setdefault(actual, lead)
                if previous[2] != forecast:
                    predicted.setdefault(forecast, lead)
                for kind in observed.keys() & predicted.keys():
                    self.errors[0 if kind else 1].append(abs(int(observed.pop(kind)-predicted.pop(kind))))
            previous = lead, actual, forecast

    def report(self, name):
        print(name)
        for label, counts in zip(("00–19", "20–39", "40–60"), self.bins):
            print(label, '分  N 命中 漏報 誤報 排除', *counts)
        print('合計  N 命中 漏報 誤報 排除', *self.bins.sum(axis=0))
        for kind, errors in zip(("起雨", "停雨"), self.errors):
            print(kind, '配對數', len(errors), 'MAE 分', np.mean(errors) if errors else '無法計算')


def compare(solo, matched, leads, truth, predictions):
    # Mask by availability only. Keep every lead on which a method is wrong.
    common = [a if None not in row else None for a, *row in zip(truth, *predictions, strict=True)]
    for own, shared, pred in zip(solo, matched, predictions, strict=True):
        own.add(leads, truth, pred)
        shared.add(leads, common, pred)


def replay(file):
    with np.load(file, allow_pickle=False) as data:
        frames, times, issued = (data[k] for k in ['fields', 'times', 'issued'])
    if not ((np.diff(times)>0).all() and (issued>=times).all() and frames.shape==(len(times),280,200)):
        raise ValueError("invalid dates or regional grid")
    def date(t):
        zone = datetime.timezone(datetime.timedelta(hours=8))
        return datetime.datetime.fromtimestamp(int(t)*60, zone).isoformat()
    print('檔案', Path(file).name, len(times), date(times[0]), date(times[-1]))
    print('發布後下一整分鐘起報。未來同格 3×3 至少 3 點有效才取中位數，門檻 0.3 mm/h。')
    print('比較同一地點、起報及有效時間。缺測及無解列入排除，事件配對不跨越缺測或非 10 分鐘間隔。')
    solo, matched = [Score() for _ in NAMES], [Score() for _ in NAMES]
    failures = [0]*len(NAMES)
    # Fixed spatial lattice selected independently of future observations.
    points=[(63,162),(79,170),(95,117),(110,92),(128,214),(120,180),(136,170),(150,200),(129,133),(65,73),(100,60),(140,220)]
    for k in range(5, len(times)-1):
        now = int(issued[k])+1
        past = np.where((times<=times[k]) & (issued<now))[0][-12:]
        target = np.where((times>=now) & (times<=now+60))[0]
        if len(past)<6 or not len(target):
            continue
        leads = times[target]-now
        history = frames[past]
        for x, y in points:
            truth = [truth_at(frames[j], x, y) for j in target]
            predictions = []
            for mode in range(len(NAMES)):
                try:
                    rates, _ = estimate(history, times[past], now, x, y, mode)
                except ValueError:
                    failures[mode] += 1
                    predictions.append([None]*len(target))
                else:
                    predictions.append([wet(rates[dt]) for dt in leads])
            compare(solo, matched, leads, truth, predictions)
    print('無解起報次數', *[f"{name} {count}" for name, count in zip(NAMES, failures)])
    for title, results in [('三法共同樣本', matched), ('各自有效樣本', solo)]:
        print('\n'+title)
        for name, result in zip(NAMES, results):
            result.report(name)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument("archive")
    p.add_argument("--xml",nargs='+')
    a=p.parse_args()
    if a.xml:pack(a.xml,a.archive)
    replay(a.archive)
