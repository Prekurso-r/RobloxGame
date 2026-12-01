#!/usr/bin/env python3
"""
Progression simulator for Cast a Critter.

Mirrors the Luau game math (src/shared/Economy.luau, Roller.luau and src/shared/Config/*) and plays
it with a simple bot: fish the deepest unlocked biome, keep or sell each catch, buy the cheapest
upgrade/tank that is a small fraction of the next big goal, buy the next biome gate or rebirth
(whichever is cheaper) as soon as it is affordable. The first three catches follow the Starter Gift
script. Luck events are ignored (they only make real progression faster).

IMPORTANT: this does NOT read the Luau files. When you change a number in src/shared/Config/, change
the matching entry in CONFIG below, run this, and check the printed timeline still matches the targets.

    python3 tools/balance_sim.py            # report (30 simulated players, ~1 minute)
    python3 tools/balance_sim.py --seeds 10 # faster, noisier

Targets the shipped config was fitted to (typical player, median):
    rebirths   1st ~6 min, 2nd ~17 min, 3rd ~28 min, 5th ~50 min, 10th ~1h45, 20th ~4h, 40th ~13h
    biomes     Jungle ~35 min, Desert ~1h15, Lava ~3h, Nebula ~6h
    first catch of a rarity (any biome)
               Mythic 1h, Divine 3h, Celestial 6h, Cosmic 11h, Eternal 24h, Secret 45h
"""
import argparse, math, random, statistics

CONFIG = dict(
    # id, oneIn, incomeMult, rollTime  (Rarities.luau)
    rarities=[("Common", 1, 1, 0), ("Uncommon", 4, 3, 0), ("Rare", 15, 10, 0), ("Epic", 60, 40, .5),
              ("Legendary", 300, 200, 1), ("Mythic", 4000, 3000, 1.5), ("Divine", 28000, 28000, 2),
              ("Celestial", 80000, 105600, 2.5), ("Cosmic", 200000, 350000, 3),
              ("Eternal", 550000, 1375000, 3.5), ("Secret", 1300000, 5200000, 4)],
    variants=dict(Common=2, Uncommon=2),            # critters per rarity per biome (Critters.luau); default 1
    # name, unlockCost, incomeMult, (index luck, index income)  (Biomes.luau)
    biomes=[("Frozen Lake", 0, 1, (.5, .1)), ("Jungle River", 1.5e6, 1e3, (.5, .1)),
            ("Desert Oasis", 120e9, 1e6, (.75, .15)), ("Lava Lake", 400e15, 1e9, (1, .2)),
            ("Nebula Pond", 6e24, 1e12, (1.5, .25))],
    mutations=[("Galaxy", 3000, 100), ("Rainbow", 400, 15), ("Diamond", 75, 5), ("Gold", 15, 2), ("Normal", 1, 1)],
    base_income=2,                                   # Critters.BASE_INCOME
    # baseCost, growth, maxLevel, perLevel  (Upgrades.luau)
    bait=(100, 1.85, 60, .2), rod=(50, 1.8, 60, .08), reel=(40, 2.0, 32, .05),
    bite=4, minbite=.75,                             # Progression.Fishing
    slots=dict(start=6, max=30, base=1000, growth=3.8, sell=60),   # Progression.Plot
    # Progression.Rebirth (cost = base * depth^depthExp * product of growth_i, see Economy.rebirthCost)
    rebirth=dict(base=1.5e5, gStart=3.2, gEnd=2.1, decay=.93, depthExp=1, inc=2, luck=.5),
    starter=["Rare", "Epic", "Legendary"],           # Progression.Tutorial.starterRarities
    roulette=4.0, cast_overhead=1.5,                 # client-side pacing assumptions (UI)
)

def run(cfg, hours=60, seed=1, max_rebirths=3, stop_key=None, verbose=False):
    rng = random.Random(seed)
    R = cfg["rarities"]; rar_rf = list(reversed(R))
    t=0.0; cash=0.0; up=dict(bait=0,rod=0,reel=0); slots=cfg["slots"]["start"]
    crit=[]  # base incomes
    biome_unlocked=1; rebirths=0
    found={}  # (biome,rarity,variant) discovered (persist)
    idx_done=set()
    firsts={}; events=[]
    def idx_bonus():
        l=i=0
        for b in idx_done:
            l+=cfg["biomes"][b][3][0]; i+=cfg["biomes"][b][3][1]
        return l,i
    def luck():
        bc,bg,bm,bp=cfg["bait"]
        il,_=idx_bonus()
        return 1+up["bait"]*bp+rebirths*cfg["rebirth"]["luck"]+il
    def gm():
        _,ii=idx_bonus()
        return cfg["rebirth"]["inc"]**rebirths*(1+ii)
    def income(): return sum(crit)*gm()
    def cost(u):
        c,g,m,p=cfg[u]; return c*g**up[u]
    def slotcost(): s=cfg["slots"]; return s["base"]*s["growth"]**(slots-s["start"])
    def rcost(n=None, depth_idx=None):
        r=cfg["rebirth"]; n=rebirths if n is None else n
        di=(biome_unlocked-1) if depth_idx is None else depth_idx
        depth=cfg["biomes"][di][2]**r.get("depthExp",1)
        mult=1.0
        for i in range(n):
            mult*=r["gEnd"]+(r["gStart"]-r["gEnd"])*r["decay"]**i
        return r["base"]*depth*mult
    def pick(tiers,lk):
        for k in tiers:
            n=k[1]
            if n<=1 or rng.random()<min(1,lk/n): return k
        return tiers[-1]
    def mark(name):
        if name not in firsts: firsts[name]=t
    end=hours*3600
    last_lk_report=0
    casts=0; H={}
    while t<end and rebirths<=max_rebirths and not (stop_key and stop_key in firsts):
        lk=luck(); mlk=math.sqrt(lk)
        if casts>=len(cfg.get("starter",())):
            surv=1.0
            for k in rar_rf:   # rarest first, same order as Roller.pick
                pk=1.0 if k[1]<=1 else min(1.0,lk/k[1])
                prob=surv*pk; surv*=(1-pk)
                H[k[0]]=H.get(k[0],0.0)+prob
                if H[k[0]]>=0.6931 and f"{k[0]} med" not in firsts: firsts[f"{k[0]} med"]=t
        rl,bg=cfg["bait"],None
        bite=max(cfg["minbite"],cfg["bite"]*(1-cfg["reel"][3])**up["reel"])
        if casts<len(cfg.get("starter",())): bite=1.5
        if casts<len(cfg.get("starter",())):
            rar=[r for r in R if r[0]==cfg["starter"][casts]][0]
        else:
            rar=pick(rar_rf,lk)
        mut=pick(cfg["mutations"],mlk)
        spread=.6+rng.random()**3*1.4
        size=spread*(1+up["rod"]*cfg["rod"][3])
        b=biome_unlocked-1; bm=cfg["biomes"][b][2]
        inc_base=cfg["base_income"]*bm*rar[2]*mut[2]*size
        dt=bite+cfg["roulette"]+rar[3]+cfg["cast_overhead"]
        t+=dt; cash+=income()*dt; casts+=1
        nv=cfg["variants"].get(rar[0],1); v=rng.randrange(nv)
        mark(f"{rar[0]} first"); 
        found[(b,rar[0],v)]=1
        tot=sum(1 for r in R for _ in range(cfg["variants"].get(r[0],1)))
        if b not in idx_done and sum(1 for k in found if k[0]==b)>=tot:
            idx_done.add(b); mark(f"Index page {cfg['biomes'][b][0]} (r{rebirths})")
        # keep/sell
        gmv=gm()
        if len(crit)<slots: crit.append(inc_base)
        else:
            w=min(range(len(crit)),key=lambda i:crit[i])
            if inc_base>crit[w]:
                cash+=crit[w]*gmv*cfg["slots"]["sell"]; crit[w]=inc_base
            else: cash+=inc_base*gmv*cfg["slots"]["sell"]
        # spending
        for _ in range(200):
            nxt=cfg["biomes"][biome_unlocked][1] if biome_unlocked<len(cfg["biomes"]) else None
            rc=rcost()
            if nxt is not None and nxt<=rc:
                target=nxt
                if cash>=nxt:
                    cash-=nxt; biome_unlocked+=1
                    mark(f"Gate {cfg['biomes'][biome_unlocked-1][0]}"); continue
            else:
                target=rc
                if cash>=rc:
                    cash=0; rebirths+=1; up=dict(bait=0,rod=0,reel=0); crit=[]
                    events.append(("rebirth",rebirths,t)); mark(f"Rebirth {rebirths:02d}"); break
            opts=[]
            for u,mx in (("bait",cfg["bait"][2]),("rod",cfg["rod"][2]),("reel",cfg["reel"][2])):
                if up[u]<mx: opts.append((cost(u),u))
            if slots<cfg["slots"]["max"]: opts.append((slotcost(),"slot"))
            if not opts: break
            c,u=min(opts)
            if c<=cash and c<=0.3*target:
                cash-=c
                if u=="slot": slots+=1
                else: up[u]+=1
            else: break
    return dict(firsts=firsts,casts=casts,t=t,rebirths=rebirths,luck=luck(),up=up,slots=slots,
                biome=biome_unlocked,income=income(),cash=cash)


def pct(xs, p):
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int(p * len(xs)))]

def fmt_min(h):
    return f"{h*60:5.0f} min" if h < 3 else f"{h:5.1f} h  "

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", type=int, default=30)
    ap.add_argument("--hours", type=float, default=100)
    args = ap.parse_args()
    seeds = range(1, args.seeds + 1)
    res = [run(CONFIG, args.hours, s, 200) for s in seeds]
    print(f"{args.seeds} simulated players, up to {args.hours:g} h each\n")
    print(f"{'milestone':16s} {'p10':>9s} {'median':>9s} {'p90':>9s}")
    def row(key, label=None):
        ts = [r["firsts"][key] / 3600 for r in res if key in r["firsts"]]
        if len(ts) * 2 < len(res):
            print(f"{label or key:16s}   (reached by {len(ts)}/{len(res)} only)")
            return
        print(f"{label or key:16s} {fmt_min(pct(ts, .1))} {fmt_min(statistics.median(ts))} {fmt_min(pct(ts, .9))}")
    for n in (1, 2, 3, 5, 10, 20, 40):
        row(f"Rebirth {n:02d}", f"rebirth {n}")
    for name in ("Jungle River", "Desert Oasis", "Lava Lake", "Nebula Pond"):
        row(f"Gate {name}", "gate " + name.split()[0])
    print("\nfirst catch of a rarity (median of the 50%-chance time along each run):")
    for name in ("Epic", "Legendary", "Mythic", "Divine", "Celestial", "Cosmic", "Eternal", "Secret"):
        row(f"{name} med", name)
    print(f"\nmedian luck at end: {statistics.median(r['luck'] for r in res):.1f}, "
          f"rebirths at end: {statistics.median(r['rebirths'] for r in res):.0f}, "
          f"casts/hour: {statistics.median(r['casts'] / (r['t'] / 3600) for r in res):.0f}")

if __name__ == "__main__":
    main()
