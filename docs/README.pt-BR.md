<div align="center">

<img src="./assets/logo.png" alt="Mascote do AiOverviewControl" width="140" />

# AiOverviewControl

**Todas as cotas de IA que você paga, ao vivo na barra do Dux Shell.**

Um plugin para o [Dux Shell](https://github.com/duxlabs-dev/dux-shell) (antigo DankMaterialShell) que acompanha
cota, cobrança, autenticação e uso local de 50+ provedores de IA — localmente, com honestidade
e sem nenhum serviço externo.

[![Release](https://img.shields.io/github/v/release/bernardopg/AiOverviewControl?color=8B5CF6&label=release)](https://github.com/bernardopg/AiOverviewControl/releases/latest)
[![Dux Shell](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Fbernardopg%2FAiOverviewControl%2Fmain%2Fplugin.json&query=%24.requires_dms&label=Dux%20Shell&color=7C3AED)](./installation.md)
[![CI](https://github.com/bernardopg/AiOverviewControl/actions/workflows/ci.yml/badge.svg)](https://github.com/bernardopg/AiOverviewControl/actions/workflows/ci.yml)
[![Security](https://github.com/bernardopg/AiOverviewControl/actions/workflows/security.yml/badge.svg)](https://github.com/bernardopg/AiOverviewControl/actions/workflows/security.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/bernardopg/AiOverviewControl/badge)](https://scorecard.dev/viewer/?uri=github.com/bernardopg/AiOverviewControl)
[![OpenSSF Best Practices](https://www.bestpractices.dev/projects/15913/badge)](https://www.bestpractices.dev/projects/15913)
[![cobertura](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Fbernardopg%2FAiOverviewControl%2Fmain%2Fdocs%2Fbadges.json&query=%24.coverage&label=cobertura&suffix=%25&color=22C55E)](./development-gates.md#statement-coverage)
[![provedores](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Fbernardopg%2FAiOverviewControl%2Fmain%2Fdocs%2Fbadges.json&query=%24.providers&label=provedores&color=8B5CF6)](./providers.md)
[![idiomas](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Fbernardopg%2FAiOverviewControl%2Fmain%2Fdocs%2Fbadges.json&query=%24.languages&label=idiomas&color=00BFA5)](./i18n-crowdin.md)
[![Downloads](https://img.shields.io/github/downloads/bernardopg/AiOverviewControl/total?color=0EA5E9&label=downloads)](https://github.com/bernardopg/AiOverviewControl/releases)
[![Licença](https://img.shields.io/github/license/bernardopg/AiOverviewControl?color=64748B)](../LICENSE)

[**Demonstração**](#-demonstração) · [**Instalar**](#-início-rápido) · [**Capturas**](#-de-perto) · [**Provedores**](./providers.md) · [**Documentação**](#-documentação) · [**Apoie**](#-apoie-o-projeto) · [English](../README.md)

<br />

<img src="./assets/banner.jpg" alt="AiOverviewControl" width="100%" />

</div>

## 🎬 Demonstração

<div align="center">

<img src="./assets/demo.gif" alt="Demonstração do AiOverviewControl" width="100%" />

<sub><a href="./assets/demo.mp4">MP4 em alta qualidade (1080p60)</a></sub>

</div>

## ✨ Por que AiOverviewControl

Você paga Claude, Codex, Copilot, OpenRouter… e cada um esconde a cota num
painel, CLI ou API diferente. O AiOverviewControl lê cada provedor
**de forma independente e na sua máquina**, e mostra uma visão única.

Ele mostra dados medidos quando existe uma fonte real, e diz claramente quando
um provedor só confirma autenticação ou é apenas informativo. Nada de raspar
painéis. Nada de porcentagens inventadas.

## 🚀 Recursos

<table>
<tr>
<td width="50%" valign="top">

**📊 Um painel, 50+ provedores**<br />
Cota, saldo, analytics e autenticação lado a lado, com visão geral da frota:
carga média, provedor mais usado e próximo reset. 🔍 **Detectar provedores**
encontra as ferramentas, logins e chaves de API já presentes no computador e
passa a acompanhá-los com um clique.

</td>
<td width="50%" valign="top">

**🎯 Uma pílula que diz a verdade**<br />
Escolha qual janela de cota cada provedor mostra na barra, ou siga a mais
apertada, como cota usada ou restante. Um limite semanal esgotado assume a
barra. Saldos e gastos sem referência para comparar aparecem como valores
simples (`¥9.34`, `$9.78`), sem barra falsa nem cor de alerta, e o OpenRouter
pode mostrar o limite da key, o saldo da key ou os créditos da conta. As
configurações mostram cada mudança numa prévia ao vivo; passe o mouse na barra
para ver cada janela e o reset.

</td>
</tr>
<tr>
<td valign="top">

**🤖 Telemetria local detalhada**<br />
Claude, Codex, OpenCode, 9Router, pi, oh-my-pi, T3 Code, Goose, Factory Droid, Ori e Hermes mostram tokens, custo, modelos e projetos
com gráfico de sete dias — lidos de dados que já estão no seu disco. Acompanhe
várias contas Claude lado a lado, cada uma com seu próprio `CLAUDE_CONFIG_DIR`,
e cada conta Google conectada como seu próprio
[card do Antigravity](./configuration.md#multiple-antigravity-accounts).
Claude e Codex também mostram créditos, uso extra e resets de limite, e podem
usar um reset disponível após confirmação. Uma
[ponte opcional com a status line](./configuration.md#claude-code-status-line-bridge)
deixa o próprio Claude Code repassar o uso de 5 horas e semanal enquanto você trabalha.

</td>
<td valign="top">

**🔔 Alertas de cota**<br />
Notificações em 75, 85 ou 95% — ou limites por provedor — atualizadas no
lugar, sem enxurrada. Clique numa para abrir o card do provedor. Um card no
Dashboard mantém os provedores mais usados na visão geral.

</td>
</tr>
<tr>
<td valign="top">

**🛡️ Privado e resiliente**<br />
Segredos nunca aparecem, e as chaves de API podem ficar no chaveiro do desktop.
Um provedor com falha nunca esconde os saudáveis. Nenhum endpoint pago é
chamado só para testar uma chave.

</td>
<td valign="top">

**🌍 Cinco idiomas**<br />
English, Português (Brasil), Español, Deutsch e 简体中文 — incluindo todos os
rótulos que os adaptadores dos provedores enviam.

</td>
</tr>
</table>

## 📸 De perto

<table>
<tr>
<td align="center" width="50%"><img src="./assets/screens/dashboard.png" alt="Painel com o destaque do Codex e o resumo geral" /><br /><sub><b>Painel</b> — o provedor mais usado no topo, carga, risco e próximo reset</sub></td>
<td align="center" width="50%"><img src="./assets/screens/dashboard-providers.png" alt="Cartões de provedores com cotas, saldo simples do OpenRouter e telemetria de agentes" /><br /><sub><b>Todos os provedores lado a lado</b> — cotas em cor, saldos e telemetria como valores simples</sub></td>
</tr>
<tr>
<td align="center" width="50%"><img src="./assets/screens/dashboard-claude.png" alt="Cartão do Claude expandido com créditos e resets de limite" /><br /><sub><b>Créditos e resets de limite</b> — limite de gasto, gasto do mês e resets disponíveis</sub></td>
<td align="center" width="50%"><img src="./assets/screens/dashboard-telemetry.png" alt="Cartão do pi expandido com telemetria local e gráfico de sete dias" /><br /><sub><b>Telemetria local de agentes</b> — custo, tokens e gráfico de sete dias lidos do seu disco</sub></td>
</tr>
<tr>
<td align="center" width="50%"><img src="./assets/settings.png" alt="Janela de configurações" /><br /><sub><b>Janela de configurações</b> — prévia ao vivo; também em Configurações do Dux Shell → Plugins</sub></td>
<td align="center" width="50%"><img src="./assets/about.png" alt="Janela Sobre" /><br /><sub><b>Sobre</b> — versão, desenvolvedor e formas de apoiar o projeto</sub></td>
</tr>
</table>

## ⚡ Início rápido

> [!IMPORTANT]
> O AiOverviewControl 2.0 exige o **Dux Shell 2.0 ou mais recente**. No DMS 1.6, continue
> na [1.22.0](https://github.com/bernardopg/AiOverviewControl/releases/tag/v1.22.0)
> até a sua distribuição publicar o Dux Shell 2.0.

**1. Instale** pela loja de plugins do Dux Shell:

```bash
dms plugins install aiOverviewControl
```

Ou procure **AiOverviewControl** em Configurações do Dux Shell → Plugins, ou no
[diretório de plugins do Dux Shell](https://duxlabs.dev/plugins).

**2. Adicione o widget** a uma seção da barra nas configurações do Dux Shell.

**3. Entre** nos provedores que você usa. O conjunto padrão precisa de:

```bash
command -v bash jq curl codex claude gh
codex login && claude auth status && gh auth status
```

Clique em 🔍 **Detectar provedores** no cabeçalho do painel para encontrar e
acompanhar de uma vez todos os provedores já configurados neste computador, ou
abra a janela de configurações ⚙ para ativar mais manualmente — cada um mostra
se a CLI ou a credencial está pronta.

> [!TIP]
> Associe o painel a um atalho: `dms ipc call aiOverviewControl toggle`.
> Veja todos os comandos em [Uso](./usage.md#ipc-commands).

Prefere um arquivo de release ou um checkout do git? Veja [Instalação](./installation.md).

## 🧩 Provedores

| Cobertura | O que você recebe | Exemplos |
| --- | --- | --- |
| **Cota** | Uso real em % e horário do reset | Codex, Copilot, Cursor, Antigravity, Grok Bot, OpenCode Go, Z.ai, xAI, QwenCloud |
| **Saldo** | Crédito pré-pago restante | Kimi, DeepSeek, OpenRouter, Neuralwatt, OpenCode Console, Cline, Ollama Cloud, Vercel AI Gateway |
| **Analytics** | Tokens, custo e modelos a partir de dados locais ou relatórios de gasto | Claude, 9Router, pi, oh-my-pi, T3 Code, Goose, Factory Droid, Ori, Hermes, Cloudflare, Anthropic API, OpenAI API |
| **Autenticação** | Checagem de credencial, sem números de uso | Mistral, Qwen, Groq, Cohere, NVIDIA |
| **Runtime local** | Modelos, sessões e agentes ativos locais | Ollama, Vertex AI, Herdr |
| **Informativo** | Link para a página oficial de uso | Kiro, Warp, Perplexity, Amp |

A lista completa, as fontes de dados e as credenciais estão em [Provedores](./providers.md).

> **Privacidade:** cada credencial é enviada só para a API oficial do próprio provedor.
> O plugin faz três chamadas opcionais a terceiros, cada uma com uma forma
> documentada de desligar (`AIOC_NO_LITELLM=1`, `AIOC_NO_DOH_FALLBACK=1`, `AIOC_NO_FX=1`),
> e grava caches só em `${XDG_CACHE_HOME:-~/.cache}/AiOverviewControl/`. Veja
> [Network endpoints](./usage.md#network-endpoints) e o
> [mecanismo de acesso do Antigravity](./usage.md#antigravity-access-mechanism) (em inglês).

## 📚 Documentação

A [versão 2.11.4](./releases/2.11.4.md) mostra o uso real do Antigravity para o
login que o app atual e o CLI `agy` compartilham. A
[versão 2.11.3](./releases/2.11.3.md) encontra o login que o app Antigravity
atual e o CLI `agy` compartilham. A
[versão 2.11.2](./releases/2.11.2.md) mostra as opções novas na janela de
configurações logo após a atualização. A
[versão 2.11.1](./releases/2.11.1.md) alargou a linha de progresso do tempo na
barra. A [versão 2.11.0](./releases/2.11.0.md) trouxe essa linha e a contagem
regressiva até a renovação da cota. Use a busca nas
configurações para encontrar a opção. Na seção do painel, ajuste a quantidade
de provedores e o tom do [cartão de cotas de IA](./usage.md#the-dashboard-card).
O editor da visão geral do Dux Shell compartilha essas opções e controla o tamanho do cartão.

Consulte o [histórico de versões](../CHANGELOG.md). O indicador de cobertura
mede [instruções shell](./development-gates.md#statement-coverage). A suíte
nativa testa separadamente o widget, as configurações e o cartão.

Vindo do DMS 1.6? Leia o [guia de atualização 2.0.0](./releases/2.0.0.md) (em inglês).
Veja também [conversão de custos e privacidade](./currency.md), [módulos de runtime](./refactoring.md)
e [regras de PR e publicação](./repository-rules.md).

A documentação detalhada está em inglês.

| | |
| --- | --- |
| [Uso](./usage.md) | Pílula, popout, cards, teclado, IPC, histórico, privacidade |
| [Instalação](./installation.md) | Loja, arquivo e git; atualizações |
| [Configuração](./configuration.md) | Todas as opções, variáveis de ambiente, checagens |
| [Provedores](./providers.md) | Matriz de cobertura e fontes de dados |
| [Solução de problemas](./troubleshooting.md) | Cards ausentes, credenciais, notificações |
| [Arquitetura](./architecture.md) | Fluxo de execução e contrato dos adaptadores |
| [Traduções](./i18n-crowdin.md) | Idiomas e Crowdin |
| [Contribuindo](../CONTRIBUTING.md) | Checagens locais e convenções |
| [Gates de desenvolvimento](./development-gates.md) | Testes, cobertura de statements, fuzzing e gates de CI (em inglês) |
| [Governança](../GOVERNANCE.md) | Decisões, papéis, revisão de código, continuidade |
| [Roadmap](./roadmap.md) | O que está planejado para o próximo ano, e o que não está |
| [Modelo de segurança](./security.md) | Requisitos de segurança e assurance case |
| [Política de segurança](../.github/SECURITY.md) | Relato de vulnerabilidades, verificação de releases |
| [Código de conduta](../CODE_OF_CONDUCT.md) | Contributor Covenant 2.1 |
| [Changelog](../CHANGELOG.md) | Histórico de versões |

## 💜 Apoie o projeto

O [diretório de plugins do Dux Shell](https://duxlabs.dev/plugins) ordena os plugins pelas
reações 👍 na issue de registro de cada um. Uma reação é a coisa mais útil que
você pode fazer — ela decide se outros usuários do Dux Shell vão
encontrar o plugin.

<div align="center">

[![Vote no Dux Shell Plugins](https://img.shields.io/badge/Dux%20Shell%20Plugins-%F0%9F%91%8D%20votar-8B5CF6?style=for-the-badge)](https://github.com/duxlabs-dev/dux-plugin-registry/issues/358)
[![Estrela no GitHub](https://img.shields.io/github/stars/bernardopg/AiOverviewControl?style=for-the-badge&color=FFC400&label=estrela)](https://github.com/bernardopg/AiOverviewControl/stargazers)

[![GitHub Sponsors](https://img.shields.io/badge/GitHub%20Sponsors-EA4AAA?style=for-the-badge&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/bernardopg)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-FF5E5B?style=for-the-badge&logo=kofi&logoColor=white)](https://ko-fi.com/bernardopg)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/wctwom9emu)

</div>

Achou um bug ou tem uma ideia? [Abra uma issue](https://github.com/bernardopg/AiOverviewControl/issues/new/choose).

## 👥 Contribuidores

<div align="center">

<!-- CONTRIBUTORS:START - generated by scripts/render-contributors -->

<a href="https://github.com/bernardopg" title="bernardopg"><img src="https://avatars.githubusercontent.com/u/69475128?v=4&s=112" width="56" height="56" alt="bernardopg" /></a>
<a href="https://github.com/gtheys" title="gtheys"><img src="https://avatars.githubusercontent.com/u/527237?v=4&s=112" width="56" height="56" alt="gtheys" /></a>
<a href="https://github.com/Luna161" title="Luna161"><img src="https://avatars.githubusercontent.com/u/268031236?v=4&s=112" width="56" height="56" alt="Luna161" /></a>
<a href="https://github.com/arqueon" title="arqueon"><img src="https://avatars.githubusercontent.com/u/66568719?v=4&s=112" width="56" height="56" alt="arqueon" /></a>
<a href="https://github.com/goulartdev" title="goulartdev"><img src="https://avatars.githubusercontent.com/u/16469407?v=4&s=112" width="56" height="56" alt="goulartdev" /></a>
<a href="https://github.com/emmsixx" title="emmsixx"><img src="https://avatars.githubusercontent.com/u/56744133?v=4&s=112" width="56" height="56" alt="emmsixx" /></a>
<a href="https://github.com/Murat65536" title="Murat65536"><img src="https://avatars.githubusercontent.com/u/99989538?v=4&s=112" width="56" height="56" alt="Murat65536" /></a>
<a href="https://github.com/ReillyBrogan" title="ReillyBrogan"><img src="https://avatars.githubusercontent.com/u/4309817?v=4&s=112" width="56" height="56" alt="ReillyBrogan" /></a>
<a href="https://github.com/gouwazi" title="gouwazi"><img src="https://avatars.githubusercontent.com/u/23072555?v=4&s=112" width="56" height="56" alt="gouwazi" /></a>
<a href="https://github.com/UN-9BOT" title="UN-9BOT"><img src="https://avatars.githubusercontent.com/u/111110804?v=4&s=112" width="56" height="56" alt="UN-9BOT" /></a>
<a href="https://github.com/SkippySteve" title="SkippySteve"><img src="https://avatars.githubusercontent.com/u/69158610?v=4&s=112" width="56" height="56" alt="SkippySteve" /></a>
<a href="https://github.com/ianptkcs" title="ianptkcs"><img src="https://avatars.githubusercontent.com/u/162713721?v=4&s=112" width="56" height="56" alt="ianptkcs" /></a>
<a href="https://github.com/alvorithm" title="alvorithm"><img src="https://avatars.githubusercontent.com/u/807608?v=4&s=112" width="56" height="56" alt="alvorithm" /></a>
<a href="https://github.com/DotRedstone" title="DotRedstone"><img src="https://avatars.githubusercontent.com/u/77906069?v=4&s=112" width="56" height="56" alt="DotRedstone" /></a>
<a href="https://github.com/cauliyang" title="cauliyang"><img src="https://avatars.githubusercontent.com/u/38903141?v=4&s=112" width="56" height="56" alt="cauliyang" /></a>
<a href="https://github.com/brunofin" title="brunofin"><img src="https://avatars.githubusercontent.com/u/8077237?v=4&s=112" width="56" height="56" alt="brunofin" /></a>

<!-- CONTRIBUTORS:END -->

Contribuições são bem-vindas — comece por [CONTRIBUTING.md](../CONTRIBUTING.md).

</div>

---

<div align="center">
<sub>Licença MIT · feito com 💜 para a comunidade <a href="https://github.com/duxlabs-dev/dux-shell">Dux Shell</a></sub>
</div>
