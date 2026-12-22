# RX 580 16 GB + Qwen4-35B-A3B + OpenCode: configuração testada

Implantação do bundle `v0.5.0` (Strata 0.2.37, engine 0.1.89) numa RX 580 2048SP de 16 GB, com o servidor num container
sem acesso à internet e o OpenCode como cliente. Não altera a engine nem os patches deste repositório.

**Máquina:** Ryzen 7 5700G, 62 GB de RAM, Ubuntu 24.04, kernel 7.0, RX 580 2048SP 16 GB (`1002:6fdf`, PCIe 3.0 x16),
OpenCode 2.6.4. Medido em 2026-12-22.

## Resultados

Mesmo prompt curto de código, 200 tokens, temperatura 0, contexto de 32K, uma rodada por configuração:

| Modelo | Reserva de VRAM | Geração |
|---|---:|---:|
| Compact (`.strata`), MTP 4 | 640 MiB | 11,2 tok/s |
| Compact (`.strata`), MTP 4 | 1400 MiB | 11,2 tok/s |
| **GSQ-RCO IQ3_S (GGUF), MTP 3** | 640 MiB | **34,2 tok/s** |
| **GSQ-RCO IQ3_S (GGUF), MTP 3** (`config.json`) | 960 MiB | **30 a 34 tok/s** (3 rodadas) |

- Prompt de ~11 mil tokens com o IQ3_S: 186 a 190 tok/s, cerca de 60 s (medido com reserva de 640 MiB).
- OpenCode (ler, criar e executar um arquivo): 29 a 36 tok/s. A primeira mensagem leva cerca de 1 minuto, pelo tamanho do
  prompt de sistema; nas seguintes o cache reduz a leitura para menos de 1 s.
- Respostas muito curtas: cerca de 22 tok/s.

## Observações de configuração

- **Use GGUF, não `.strata`, nesta placa.** O Compact ficou 3x mais lento mesmo com 99 a 100% dos experts na GPU, clock no
  máximo e ~55 °C. Pela leitura do código, o caminho `.strata` parece cair em kernels genéricos aqui; não foi feito profiling.
- **`--vram-reserve-mib 960`**: com 640 sobraram 500 MiB durante o uso, abaixo dos 512 MiB que a engine pede. Com 960 sobram
  cerca de 970 MiB ao carregar.
- **`--resident-experts` com `STRATA_PIN_GUARD=0`**: os experts fora da VRAM (~2 GB) ficam na RAM, sem leitura de disco.
  Com o Compact esse modo foi recusado pela engine.
- **`STRATA_ARENA_PIN_GIB=none`** é obrigatório em gfx803 (veja `docs/SERVE.md`).
- **iGPU AMD:** `run.sh` expõe ao container só a Polaris, achada pelo ID PCI.
- **Não use `strata launch` nem `strata update` do Strata oficial** para esta placa: não há engine oficial para gfx803.

## Instalação

Requer Docker, usuário nos grupos `docker` e `render`, e acesso a `/dev/kfd`.

1. Baixe o bundle em [vramcalculator/strata-gfx803 v0.5.0](https://github.com/vramcalculator/strata-gfx803/releases/tag/v0.5.0)
   e confira o SHA-256: `38e7cf0eb8b54447c120a73845a617baf3f418f1111952f43e02adfa64178f70`.
   As releases não são copiadas para forks.
2. De [ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF](https://huggingface.co/ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF), baixe
   `Qwen4-35B-A3B-GSQ-RCO-IQ3_S-00001-of-00002.gguf`
   (SHA-256 `4177fa7433d4f4d98a079d2520ae85316151ed883b2a2f2fd1ab05d18c2d73c6`) para `MODEL_DIR`, e
   `ngram/Qwen4-35B-A3B-ngram-Q8_0.gguf`. O teste daqui usou a tabela `Qwen4-35B-A3B-PLE-Q8_0.gguf` distribuída pelo Strata,
   que é outro arquivo; a da ISTA é a que o README principal usa.
3. Configure e prepare o modelo (cerca de 35 s, mais ~17 GB de disco):

   ```sh
   cp local.env.example local.env   # ajuste os caminhos
   ./prepare-iq3s.sh
   ```

4. Instale os serviços. Ajuste `ExecStart` em `strata-rx580.service` se o clone não estiver em `~/strata-gfx803`:

   ```sh
   cp systemd/* ~/.config/systemd/user/
   systemctl --user daemon-reload
   systemctl --user enable --now strata-rx580.service strata-rx580-proxy.socket
   loginctl enable-linger "$USER"   # sobe no boot sem login
   curl http://127.0.0.1:8080/health
   ```

5. Junte `opencode.example.json` ao seu `~/.config/opencode/opencode.json` (formato do OpenCode 2).

## Operação

```sh
systemctl --user restart strata-rx580
journalctl --user -u strata-rx580 -f
tail -f state/engine.log
```

## Segurança

- O container roda sem internet (rede Docker `--internal`), com raiz somente leitura, sem capabilities, e vê apenas o
  bundle, o modelo, a configuração e a pasta de logs.
- A API não tem chave e só é publicada em `127.0.0.1:8080`. Para expor na rede, use `--api-key` no lugar de `--no-api-key`.
- Revisão do bundle: Control e `host/server` iguais ao Strata v0.2.37 mais o patch declarado, e o binário `strata` não importa
  funções de rede nem de execução de processos. A engine é pré-compilada e não foi recompilada para comparação.

## Ainda não testado

Reboot da máquina, sessões de várias horas, contexto acima de 32K e visão.
