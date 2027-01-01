# Android no Cloud com Godot 4.7.2

O ambiente Linux x86_64 deve ter `godot` 4.7.2 estável no PATH, Bash, Python 3,
curl, unzip, tar, sed, grep e GNU coreutils. Reserve cerca de 4 GiB livres durante
a instalação. O perfil pronto ocupa aproximadamente 1,5 GiB.

## Instalar e testar

Na raiz de um checkout que contenha estes scripts, execute em Bash

```bash
./tools/android/setup.sh
source tools/android/env.sh
./tools/android/verify.sh
```

Use o primeiro comando no **Install script** do Cloud, após a instalação da Godot.
Carregue `env.sh` em cada novo terminal que precise do perfil. Os scripts de
instalação e teste já carregam as variáveis no próprio processo. A instalação
pode ser repetida e mantém a chave de debug existente.

## Usar a partir da main sem fazer merge

Se o checkout da sessão vier da `main` sem estes scripts, o bloco abaixo obtém
somente a pasta de ferramentas da branch de infraestrutura. Ele preserva os
arquivos e a branch atuais e pode ser usado no **Install script** do ambiente
`demonsurvivors` após a preparação da Godot.

```bash
set -euo pipefail
cd /workspace/demonsurvivors
git fetch --no-tags origin refs/heads/infra/android-cloud
dest=/workspace/scratch/demonsurvivors-tools
mkdir -p "$dest"
git archive FETCH_HEAD tools/android | tar -x -C "$dest"
bash "$dest/tools/android/setup.sh"
```

Em um novo terminal da mesma instância, ative o perfil e valide a exportação

```bash
source /workspace/scratch/demonsurvivors-tools/tools/android/env.sh
bash /workspace/scratch/demonsurvivors-tools/tools/android/verify.sh
```

Uma nova instância pode exigir nova instalação. Para automatizar a preparação
nas próximas sessões, salve o bloco de instalação na configuração Cloud e
publique a configuração pelo editor de ambientes. Mantenha chaves privadas
fora do Git e de imagens compartilhadas. A chave gerada é exclusiva para debug.

## Componentes e isolamento

- Temurin JDK 21.0.13.1+2, Android SDK Platform 36 rev. 2, Build Tools 36.1.0,
  Platform Tools 37.0.3 e Command-line Tools 24.0.
- Templates oficiais Godot 4.7.2 stable para Android (debug, release e fontes).
  O instalador verifica os downloads do Google, Eclipse Adoptium e Godot com
  SHA-256 ou SHA-512. Para reutilizar arquivos locais, exporte `DS_ARCHIVES`
  apontando para uma pasta com os pacotes originais, sem renomeá-los.
- O perfil reside em `/workspace/scratch/demonsurvivors-android`. Para trocar o
  destino, exporte `DS_ANDROID_DIR` com um caminho absoluto antes da instalação
  e da ativação. O perfil define `JAVA_HOME`, `ANDROID_HOME`, `ANDROID_SDK_ROOT`,
  `ANDROID_USER_HOME`, `PATH` e os diretórios XDG. A Godot usa configurações
  próprias em `$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres`.
- O teste cria um projeto Node2D descartável com GDScript, GL Compatibility,
  Landscape, ícone e importação ETC2/ASTC. A Godot importa, executa a cena em
  modo headless e exporta um APK debug com o template padrão, sem Gradle.
- O teste exige a mensagem `PROBE_OK`, verifica os erros da Godot, o CRC do ZIP,
  o alinhamento com `zipalign -c -P 16 4`, as assinaturas v2 e v3, o certificado
  local, a API 36, a orientação no manifesto, as bibliotecas ARM e os arquivos
  da cena. Em caso de sucesso exibe `APK debug validado` e o SHA-256.
  O projeto, os logs e o APK temporários são removidos ao sair.
- O teste cobre a exportação debug. A renderização em uma GPU Android, a
  instalação em dispositivo, o Gradle, AAB e a assinatura de produção exigem
  validações separadas.
