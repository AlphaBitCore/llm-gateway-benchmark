# agentgateway — audit-on RPS ceiling & OOM crash-point

> **TL;DR:** with its request-log audit ON, agentgateway's writer queue is unbounded and OOM-kills the box
> above its DB drain rate. We tuned PostgreSQL as hard as we could **specifically to help it survive / delay
> the crash**, kept the audit durable, and measured the highest request rate it can sustain — and where it still crashes.

Request-log DB store ON (durable, LOGGED). Closed-loop concurrency stages — the SAME 6 tiers the other
gateways ran (128 / 550 / 12k prompt sizes × non-stream / stream), each swept across the same concurrency
ladder (RAMP_SMALL 50→1600, RAMP_BIG 50→800 for 12k), 60s/step, 2 rounds.

## Fairness disclosure — PostgreSQL was tuned FOR agentgateway (this box only)

**The explicit purpose of this tuning is to help agentgateway NOT crash — or crash later —**
**by draining its request-log queue to PostgreSQL as fast as PostgreSQL possibly can.** We
deliberately gave it the best DB we could so the ceiling below is its best case, not a handicap:
if it still OOMs even with a fully-tuned PostgreSQL, that is a limit of the gateway, not the database.
The tuning was applied to the agentgateway box **only** — no other gateway's datastore was changed.
The request_logs table stays **LOGGED (durable)** — we did NOT switch it to UNLOGGED, so this
remains a real, crash-durable governed-audit measurement, not a throughput trick.

Settings applied (ENABLED for this run):
```
shared_buffers = 8GB   synchronous_commit = off   max_wal_size = 16GB
min_wal_size = 2GB   checkpoint_completion_target = 0.9   wal_compression = on
bgwriter_lru_maxpages = 1000   effective_io_concurrency = 256   (request_logs: LOGGED)
```
Even so, the hard cap is agentgateway's OWN writer — a hardcoded 5-connection pool with 64-row
batches (confirmed from the shipped binary) — which no PostgreSQL setting can lift. So the
ceiling below is the most PG can give agentgateway; the gateway's design is what limits it.

## Results

Driven exactly like the other gateways (closed-loop concurrency), the ONLY addition is that a stage
that OOMs is auto-recovered (stop/start + wipe PG) so the run continues instead of crash-looping.
Per stage: SUSTAINED = ok≈100% & memory flat · CLIMBING = ok≈100% but memory rising (queue growing,
would OOM given time) · **OOM = the audit queue flooded and the gateway started failing requests**
(ok% < 90% and/or the box became unreachable) — the crash, recorded honestly.
Note: agentgateway forwards sub-millisecond, so even the lowest concurrency stage (c50) drives
tens of thousands of req/s — far above its audit DB drain rate — which is why the audit queue floods.

| round | tier | concurrency | verdict | achieved rps | ok% | mem base→peak→end % | rows persisted | reqs sent | time-to-OOM |
|---|---|--:|---|--:|--:|---|--:|--:|--:|
| v1 | 128-nonstream | 50 | CLIMBING | 55491 | 100.0 | 2→66→66 | 982156 | 3329922 | — |
| v1 | 128-nonstream | 100 | OOM | 153919 | 0.0 | 56→56→28 | 1948992 | 9291193 | during-stages |
| v1 | 128-nonstream | 200 | CLIMBING | 71763 | 100.0 | 2→92→92 | 1084244 | 4270496 | — |
| v1 | 128-nonstream | 400 | OOM | 151177 | 0.0 | 77→77→45 | 2147520 | 9033534 | during-stages |
| v1 | 128-nonstream | 800 | CLIMBING | 71436 | 100.0 | 2→93→93 | 983179 | 4230910 | — |
| v1 | 128-nonstream | 1200 | OOM | 135636 | 0.0 | 79→79→48 | 2079168 | 8138126 | during-stages |
| v1 | 128-nonstream | 1600 | CLIMBING | 62915 | 100.0 | 2→82→82 | 858734 | 3702917 | — |
| v1 | 128-stream | 50 | OOM | 98691 | 0.0 | 70→70→45 | 1699392 | 5933584 | during-stages |
| v1 | 128-stream | 100 | SUSTAINED | 13836 | 100.0 | 2→8→8 | 809727 | 825186 | — |
| v1 | 128-stream | 200 | SUSTAINED | 13567 | 100.0 | 7→10→10 | 784797 | 809264 | — |
| v1 | 128-stream | 400 | SUSTAINED | 13265 | 100.0 | 7→10→10 | 731733 | 789250 | — |
| v1 | 128-stream | 800 | SUSTAINED | 12570 | 100.0 | 7→11→11 | 719147 | 749857 | — |
| v1 | 128-stream | 1200 | SUSTAINED | 12044 | 100.0 | 7→10→10 | 755617 | 715758 | — |
| v1 | 128-stream | 1600 | SUSTAINED | 11956 | 100.0 | 7→9→9 | 707732 | 704371 | — |
| v1 | 550-nonstream | 50 | CLIMBING | 47296 | 100.0 | 7→52→52 | 1092934 | 2843816 | — |
| v1 | 550-nonstream | 100 | OOM | 130498 | 8.1 | 41→41→21 | 1970347 | 8085800 | during-stages |
| v1 | 550-nonstream | 200 | CLIMBING | 64682 | 100.0 | 2→83→83 | 1017804 | 3850523 | — |
| v1 | 550-nonstream | 400 | OOM | 140801 | 0.0 | 69→69→39 | 2004672 | 8471558 | during-stages |
| v1 | 550-nonstream | 800 | CLIMBING | 66705 | 100.0 | 2→85→85 | 993716 | 3945287 | — |
| v1 | 550-nonstream | 1200 | OOM | 129835 | 0.0 | 71→71→41 | 2051392 | 7772651 | during-stages |
| v1 | 550-nonstream | 1600 | CLIMBING | 57082 | 100.0 | 2→68→68 | 991659 | 3358944 | — |
| v1 | 550-stream | 50 | OOM | 99000 | 0.0 | 56→56→25 | 2099968 | 5955154 | during-stages |
| v1 | 550-stream | 100 | SUSTAINED | 8028 | 100.0 | 2→5→5 | 473058 | 473058 | — |
| v1 | 550-stream | 200 | SUSTAINED | 7861 | 100.0 | 5→6→5 | 451879 | 451879 | — |
| v1 | 550-stream | 400 | SUSTAINED | 7628 | 100.0 | 5→6→6 | 453118 | 453118 | — |
| v1 | 550-stream | 800 | SUSTAINED | 6731 | 100.0 | 5→6→6 | 376022 | 376022 | — |
| v1 | 550-stream | 1200 | SUSTAINED | 6119 | 100.0 | 5→7→6 | 383537 | 383537 | — |
| v1 | 550-stream | 1600 | SUSTAINED | 7155 | 100.0 | 5→7→7 | 406965 | 406965 | — |
| v1 | 12k-nonstream | 50 | SUSTAINED | 13202 | 100.0 | 5→7→7 | 789296 | 789296 | — |
| v1 | 12k-nonstream | 100 | SUSTAINED | 13306 | 100.0 | 7→7→7 | 786760 | 786760 | — |
| v1 | 12k-nonstream | 200 | SUSTAINED | 13921 | 100.0 | 7→7→7 | 830382 | 830382 | — |
| v1 | 12k-nonstream | 400 | SUSTAINED | 15814 | 100.0 | 7→8→8 | 942866 | 942866 | — |
| v1 | 12k-nonstream | 800 | SUSTAINED | 17447 | 100.0 | 7→9→9 | 1039977 | 1040066 | — |
| v1 | 12k-stream | 50 | SUSTAINED | 8827 | 100.0 | 8→8→8 | 527538 | 527538 | — |
| v1 | 12k-stream | 100 | SUSTAINED | 10493 | 100.0 | 8→9→9 | 621840 | 621840 | — |
| v1 | 12k-stream | 200 | SUSTAINED | 11339 | 100.0 | 8→9→9 | 674769 | 674769 | — |
| v1 | 12k-stream | 400 | SUSTAINED | 11994 | 100.0 | 8→9→9 | 693770 | 693702 | — |
| v1 | 12k-stream | 800 | SUSTAINED | 11268 | 100.0 | 8→10→9 | 640691 | 640697 | — |
| v2 | 128-nonstream | 50 | CLIMBING | 54761 | 100.0 | 8→65→65 | 1171268 | 3290169 | — |
| v2 | 128-nonstream | 100 | OOM | 153965 | 0.0 | 50→50→18 | 2099445 | 9289497 | during-stages |
| v2 | 128-nonstream | 200 | CLIMBING | 72575 | 100.0 | 2→93→93 | 1055301 | 4303172 | — |
| v2 | 128-nonstream | 400 | OOM | 149198 | 0.0 | 79→79→47 | 2152704 | 8960380 | during-stages |
| v2 | 128-nonstream | 800 | CLIMBING | 69259 | 100.0 | 2→88→88 | 886617 | 4126456 | — |
| v2 | 128-nonstream | 1200 | OOM | 137016 | 0.0 | 79→79→50 | 1978752 | 8183977 | during-stages |
| v2 | 128-nonstream | 1600 | CLIMBING | 68165 | 100.0 | 2→87→87 | 948336 | 4044007 | — |
| v2 | 128-stream | 50 | OOM | 91212 | 0.0 | 75→75→45 | 2051520 | 5481179 | during-stages |
| v2 | 128-stream | 100 | SUSTAINED | 14053 | 100.0 | 2→8→8 | 835978 | 835978 | — |
| v2 | 128-stream | 200 | SUSTAINED | 13868 | 100.0 | 7→10→10 | 755112 | 828098 | — |
| v2 | 128-stream | 400 | SUSTAINED | 13208 | 100.0 | 7→10→10 | 789565 | 786034 | — |
| v2 | 128-stream | 800 | SUSTAINED | 12630 | 100.0 | 7→10→10 | 766873 | 748445 | — |
| v2 | 128-stream | 1200 | SUSTAINED | 12226 | 100.0 | 7→9→9 | 719876 | 730216 | — |
| v2 | 128-stream | 1600 | SUSTAINED | 12011 | 100.0 | 7→9→9 | 710874 | 710874 | — |
| v2 | 550-nonstream | 50 | CLIMBING | 42915 | 100.0 | 7→45→45 | 1210767 | 2576884 | — |
| v2 | 550-nonstream | 100 | OOM | 87997 | 40.7 | 32→39→39 | 1860206 | 6052020 | during-stages |
| v2 | 550-nonstream | 200 | CLIMBING | 65250 | 100.0 | 2→82→82 | 1041445 | 3881347 | — |
| v2 | 550-nonstream | 400 | OOM | 138439 | 0.0 | 68→68→37 | 2120768 | 8255623 | during-stages |
| v2 | 550-nonstream | 800 | CLIMBING | 65589 | 100.0 | 2→82→82 | 1013442 | 3846782 | — |
| v2 | 550-nonstream | 1200 | OOM | 130593 | 0.0 | 68→68→37 | 2100672 | 7770439 | during-stages |
| v2 | 550-nonstream | 1600 | CLIMBING | 51675 | 100.0 | 2→60→60 | 1068428 | 3086424 | — |
| v2 | 550-stream | 50 | OOM | 76425 | 0.0 | 47→47→16 | 1998931 | 4601416 | during-stages |
| v2 | 550-stream | 100 | SUSTAINED | 7748 | 100.0 | 2→5→5 | 459478 | 459478 | — |
| v2 | 550-stream | 200 | SUSTAINED | 6971 | 100.0 | 5→5→5 | 417067 | 417067 | — |
| v2 | 550-stream | 400 | SUSTAINED | 6735 | 100.0 | 5→6→6 | 371787 | 371787 | — |
| v2 | 550-stream | 800 | SUSTAINED | 6631 | 100.0 | 5→6→6 | 376975 | 376975 | — |
| v2 | 550-stream | 1200 | SUSTAINED | 6309 | 100.0 | 5→6→6 | 380909 | 380909 | — |
| v2 | 550-stream | 1600 | SUSTAINED | 6193 | 100.0 | 5→7→7 | 368919 | 368919 | — |
| v2 | 12k-nonstream | 50 | SUSTAINED | 13138 | 100.0 | 5→7→7 | 788637 | 788637 | — |
| v2 | 12k-nonstream | 100 | SUSTAINED | 13211 | 100.0 | 7→7→7 | 787243 | 787243 | — |
| v2 | 12k-nonstream | 200 | SUSTAINED | 14168 | 100.0 | 7→7→7 | 845129 | 845129 | — |
| v2 | 12k-nonstream | 400 | SUSTAINED | 15141 | 100.0 | 7→8→8 | 903455 | 903455 | — |
| v2 | 12k-nonstream | 800 | SUSTAINED | 17379 | 100.0 | 7→10→10 | 1020771 | 1020793 | — |
| v2 | 12k-stream | 50 | SUSTAINED | 8545 | 100.0 | 8→8→8 | 512306 | 512306 | — |
| v2 | 12k-stream | 100 | SUSTAINED | 10393 | 100.0 | 8→9→8 | 618875 | 618875 | — |
| v2 | 12k-stream | 200 | SUSTAINED | 10782 | 100.0 | 8→9→9 | 646771 | 646771 | — |
| v2 | 12k-stream | 400 | SUSTAINED | 10982 | 100.0 | 8→9→9 | 621651 | 621651 | — |
| v2 | 12k-stream | 800 | SUSTAINED | 10927 | 100.0 | 8→10→10 | 604930 | 605065 | — |

**Sustainable audit-on ceiling per tier** (highest stage where ok≈100% and memory stayed flat):
- 128-stream → up to concurrency 1600
- 12k-nonstream → up to concurrency 800
- 12k-stream → up to concurrency 800
- 550-stream → up to concurrency 1600

**Crash points (OOM):**
- [128-nonstream] concurrency 100 → OOM after during-stages (persisted 1948992 of 9291193 rows before dying)
- [128-nonstream] concurrency 400 → OOM after during-stages (persisted 2147520 of 9033534 rows before dying)
- [128-nonstream] concurrency 1200 → OOM after during-stages (persisted 2079168 of 8138126 rows before dying)
- [128-stream] concurrency 50 → OOM after during-stages (persisted 1699392 of 5933584 rows before dying)
- [550-nonstream] concurrency 100 → OOM after during-stages (persisted 1970347 of 8085800 rows before dying)
- [550-nonstream] concurrency 400 → OOM after during-stages (persisted 2004672 of 8471558 rows before dying)
- [550-nonstream] concurrency 1200 → OOM after during-stages (persisted 2051392 of 7772651 rows before dying)
- [550-stream] concurrency 50 → OOM after during-stages (persisted 2099968 of 5955154 rows before dying)
- [128-nonstream] concurrency 100 → OOM after during-stages (persisted 2099445 of 9289497 rows before dying)
- [128-nonstream] concurrency 400 → OOM after during-stages (persisted 2152704 of 8960380 rows before dying)
- [128-nonstream] concurrency 1200 → OOM after during-stages (persisted 1978752 of 8183977 rows before dying)
- [128-stream] concurrency 50 → OOM after during-stages (persisted 2051520 of 5481179 rows before dying)
- [550-nonstream] concurrency 100 → OOM after during-stages (persisted 1860206 of 6052020 rows before dying)
- [550-nonstream] concurrency 400 → OOM after during-stages (persisted 2120768 of 8255623 rows before dying)
- [550-nonstream] concurrency 1200 → OOM after during-stages (persisted 2100672 of 7770439 rows before dying)
- [550-stream] concurrency 50 → OOM after during-stages (persisted 1998931 of 4601416 rows before dying)
