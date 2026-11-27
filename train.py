import argparse, os, socket, time
import torch
from datasets import load_dataset
from transformers import AutoTokenizer, AutoModelForSequenceClassification
from transformers.utils import logging as hf_logging
hf_logging.set_verbosity_error()

p = argparse.ArgumentParser()
p.add_argument("--lr", type=float, default=0.001)
p.add_argument("--epochs", type=int, default=3)
p.add_argument("--samples", type=int, default=4000)
p.add_argument("--batch", type=int, default=32)
p.add_argument("--out", default="results")
a = p.parse_args()

MODEL = "google/bert_uncased_L-2_H-128_A-2"   # BERT Tiny, 4.4M parameters, far below 8 GB of memory
dev = "cuda" if torch.cuda.is_available() else "cpu"
job = os.environ.get("SLURM_JOB_ID", "local")
task = os.environ.get("SLURM_ARRAY_TASK_ID", "-")
print(f"machine={socket.gethostname()} job={job} task={task} device={dev} lr={a.lr}", flush=True)

torch.manual_seed(0)
tok = AutoTokenizer.from_pretrained(MODEL)
data = load_dataset("cornell-movie-review-data/rotten_tomatoes")
train = data["train"].shuffle(seed=0).select(range(a.samples))
val = data["validation"]

def encode(split):
    enc = tok(list(split["text"]), truncation=True, padding="max_length", max_length=64, return_tensors="pt")
    return enc["input_ids"], enc["attention_mask"], torch.tensor(list(split["label"]))

xt, mt, yt = encode(train)
xv, mv, yv = encode(val)
model = AutoModelForSequenceClassification.from_pretrained(MODEL, num_labels=2).to(dev)
opt = torch.optim.AdamW(model.parameters(), lr=a.lr)

start = time.time()
for ep in range(1, a.epochs + 1):
    model.train()
    order = torch.randperm(len(yt))
    total = 0.0
    for i in range(0, len(order), a.batch):
        idx = order[i:i + a.batch]
        out = model(input_ids=xt[idx].to(dev), attention_mask=mt[idx].to(dev), labels=yt[idx].to(dev))
        out.loss.backward()
        opt.step()
        opt.zero_grad()
        total += out.loss.item() * len(idx)
    print(f"epoch {ep}/{a.epochs}  loss={total / len(yt):.4f}", flush=True)

model.eval()
correct = 0
with torch.no_grad():
    for i in range(0, len(yv), 128):
        logits = model(input_ids=xv[i:i + 128].to(dev), attention_mask=mv[i:i + 128].to(dev)).logits
        correct += (logits.argmax(-1).cpu() == yv[i:i + 128]).sum().item()
acc = correct / len(yv)
print(f"validation accuracy={acc:.4f}  time={time.time() - start:.0f}s", flush=True)

os.makedirs(a.out, exist_ok=True)
with open(f"{a.out}/score_lr{a.lr}.txt", "w") as f:
    f.write(f"{acc:.4f} lr={a.lr}\n")
print("done", flush=True)
