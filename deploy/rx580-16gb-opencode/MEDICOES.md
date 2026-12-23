# Medições na RX 580 16 GB

Mesma máquina e bundle do [README](README.md). Temperatura 0. A saída não é idêntica entre execuções, nem com a mesma
configuração, então diferenças de poucos por cento em uma rodada só são ruído.

## 1. Formato do modelo (32K, 2026-12-22)

Mesmo prompt curto de código, 200 tokens:

| Modelo | Reserva de VRAM | Geração |
|---|---:|---:|
| Compact (`.strata`), MTP 4 | 640 MiB | 11,2 tok/s |
| Compact (`.strata`), MTP 4 | 1400 MiB | 11,2 tok/s |
| GSQ-RCO IQ3_S (GGUF), MTP 3 | 640 MiB | 34,2 tok/s |
| GSQ-RCO IQ3_S (GGUF), MTP 3 | 960 MiB | 30 a 34 tok/s |

## 2. Contexto de 128K: K/V na RAM ou só na VRAM (2026-12-22)

MTP 3, uma rodada por modo. Geração em dois turnos seguidos:

| Prompt | Modo | Leitura | Geração |
|---:|---|---:|---:|
| 21.867 tokens | auto KV-spill (padrão, usado) | 194,5 tok/s | 33,2 e 31,6 tok/s |
| 21.867 tokens | `STRATA_KV_AUTO_RESIDENT=0` | 181,4 tok/s | 31,4 e 27,4 tok/s |
| 93.522 tokens | auto KV-spill (padrão, usado) | 161,7 tok/s | 26,5 e 27,5 tok/s |
| 93.522 tokens | `STRATA_KV_AUTO_RESIDENT=0` | 162,5 tok/s | 28,0 e 27,5 tok/s |

Os dois modos acharam 3 de 3 códigos espalhados no texto. No segundo turno, o cache reduziu a leitura para ~0,7 s.

## 3. Ajuste da geração (128K, 2026-12-23)

Três rodadas alternadas por configuração, média:

| Tarefa | `--spec 3` | `--spec 3` + lookup + GR_SPLIT | `--spec 4` + lookup + GR_SPLIT (usado) |
|---|---:|---:|---:|
| Python | 34,0 | 35,6 | 35,2 tok/s |
| Texto corrido | 25,3 | 27,0 | 27,3 tok/s |
| Reescrever código | 48,6 | 52,6 | 54,6 tok/s |
| JavaScript | 39,8 | 42,7 | 45,0 tok/s |

"lookup" é `--lookup-max-t 8 --lookup-chain 2`. Na reescrita, o trecho gerado saiu igual ao original nas 9 rodadas.

Com a configuração usada, um prompt de 21.865 tokens leu a 195,1 tok/s, gerou a 37,6 e 32,1 tok/s e acertou 3 de 3 códigos.

## 4. Sem ganho comprovado

| Ajuste | Resultado |
|---|---|
| `--prefill 2048` | igual em 6,5 mil tokens |
| `--prefill 8192` | 210,6 contra 194,6 e 199,1 tok/s em 6,5 mil tokens; 207,2 contra 205,2 em 21 mil |
| Layer-major forçado (`STRATA_PREFILL_LAYER_MAJOR=1`, `STRATA_PREFILL_LM_FORCE=1`) | 209,0 tok/s em 6,5 mil; mais lento em 21 mil (189,5 contra 205,2) |
| `STRATA_PREFILL_CPU_SHARE=0` | igual |
| `STRATA_GFX906_ATTN_QUERY_SWIZZLE=1` + `STRATA_GFX906_ATTN_REDUCE12=1` | dentro do ruído |
| `STRATA_QFUSE=1`, `STRATA_SPEC_COST=1`, `--spec 2` | dentro do ruído |

Uma rodada cada, exceto a configuração de referência em 6,5 mil tokens (duas).

## 5. Onde o tempo é gasto

`STRATA_PREFILL_TIMING=1`, prompt de 6,5 mil tokens: contas dos experts 40%, GDN 15%, atenção QSA 9%, projeções QSA 6%.
Na geração, o rascunho MTP gasta ~6 ms por rodada, de 60 a 70 ms no total. Sob carga: 1206/1500 MHz e PCIe 8 GT/s x16, no
máximo. De 98 a 99% dos acessos a experts são atendidos na VRAM.
