# RX 580 16 GB + Qwen4-35B-A3B + OpenCode: configuração testada

Implantação do bundle `v0.5.0` (Strata 0.2.37, engine 0.1.89) numa RX 580 2048SP de 16 GB, com o servidor num container
sem acesso à internet e o OpenCode como cliente. Não altera a engine nem os patches deste repositório.

**Máquina:** Ryzen 7 5700G, 62 GB de RAM, Ubuntu 24.04, kernel 7.0, RX 580 2048SP 16 GB (`1002:6fdf`, PCIe 3.0 x16),
OpenCode 2.6.4. Medido em 2026-12-22 e 2026-12-23. Todas as medições, inclusive os ajustes que não ajudaram, estão em
[MEDICOES.md](MEDICOES.md).

## Resultados

Configuração atual (`config.json`): GSQ-RCO IQ3_S, contexto de 128K, MTP 4, busca de trechos repetidos e `STRATA_GR_SPLIT=1`.

| | Resultado |
|---|---:|
| Reescrever código | 54,6 tok/s |
| Criar JavaScript | 45,0 tok/s |
| Criar Python | 35,2 tok/s |
| Texto corrido | 27,3 tok/s |
| Leitura de prompt novo (7 a 22 mil tokens) | 194 a 195 tok/s |
| Primeira mensagem no OpenCode (~7 mil tokens) | 41 s (uma medição) |

As velocidades de geração são a média de 3 rodadas, com temperatura 0 e prompts curtos.

## Observações de configuração

- **Contexto de 128K:** o OpenCode gasta de 7 a 11 mil tokens só com instruções, e com 32K compactava cedo demais. A engine
  mantém 16K do contexto na VRAM e o K/V completo em 1,29 GiB de RAM (auto KV-spill). Para 32K, use `config.32k.json` e
  reduza `limit` no OpenCode.
- **`--spec 4 --lookup-max-t 8 --lookup-chain 2` e `STRATA_GR_SPLIT=1`:** ganho médio de 4 a 13% na geração sobre `--spec 3`.
- **Corte as instruções do OpenCode:** ele também carrega as skills do Claude Code. Bloquear em `permissions` as que não
  servem ao agente, mais as ferramentas de imagem e vídeo, baixou o prompt inicial de ~11 mil para ~7 mil tokens.
  `opencode.example.json` traz a lista usada aqui; retire dela o que você usa.
- **Reiniciar apaga o cache da conversa:** 93 mil tokens levam quase 10 minutos para serem relidos.
- **Use GGUF, não `.strata`, nesta placa.** O Compact ficou 3x mais lento mesmo com 99 a 100% dos experts na GPU, clock no
  máximo e ~55 °C. Pela leitura do código, o caminho `.strata` parece cair em kernels genéricos; o Compact não foi perfilado.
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

Reboot da máquina, sessões de várias horas e visão. Com a configuração atual, o maior prompt testado foi de 22 mil tokens; o
de 93 mil foi testado com `--spec 3`, sem a busca de trechos e sem `STRATA_GR_SPLIT`.
