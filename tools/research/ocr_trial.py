import sys, time, json
import easyocr

page = sys.argv[1]
t0 = time.time()
reader = easyocr.Reader(['ar', 'fa'], gpu=False, verbose=False)
t1 = time.time()
res = reader.readtext(page, detail=1, paragraph=False)
t2 = time.time()
print("load_s", round(t1 - t0, 1), "ocr_s", round(t2 - t1, 1), "boxes", len(res))
out = [{"text": t, "conf": round(float(c), 3)} for (_, t, c) in res]
json.dump(out, open(page + '.easyocr.json', 'w'), ensure_ascii=False, indent=1)
for o in out[:40]:
    print(o["conf"], o["text"])
if out:
    print("mean_conf", round(sum(o["conf"] for o in out) / len(out), 3))
