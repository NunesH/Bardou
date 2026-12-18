# Controle de Quadros: publicação com GitHub Pages + Supabase

## O que tem na pasta
- `index.html`: o painel.
- `config.js`: a conexão com o Supabase. É o único arquivo que você edita.
- `vendor/supabase.js`: biblioteca do Supabase embutida (o painel não depende de CDN).
- `supabase-setup.sql`: cria o banco (tabelas, permissões, histórico e tempo real).

## Passo a passo (cerca de 15 minutos)
1. **Supabase:** crie um projeto **novo**, só para os quadros. Não use o do financeiro pessoal.
2. **Banco:** em *SQL Editor > New query*, cole o `supabase-setup.sql`, troque os dois e-mails do começo (o seu e o do sócio) e clique em *Run*. Deve terminar mostrando `ok` e `itens_no_estoque = 10`.
3. **Usuários:** em *Authentication > Users > Add user*, crie você e o sócio (e-mail + senha, marcando *Auto Confirm User*). Os e-mails precisam ser os mesmos do passo 2.
4. **Sem cadastro aberto:** em *Authentication > Sign In / Providers*, desligue *Allow new users to sign up*.
5. **Conexão:** em *Project Settings > API*, copie a *Project URL* e a chave **publishable** (ou *anon*) para o `config.js`. Nunca use a chave *secret* ou *service_role*. O painel recusa abrir se ela estiver ali.
6. **GitHub:** crie um repositório novo (separado do financeiro pessoal) e suba os arquivos, mantendo a pasta `vendor`. Em *Settings > Pages*, escolha *Deploy from a branch > main > / (root)*.
7. Abra o endereço do Pages, entre e confira o rodapé: **Sincronizado**.
8. O sócio entra com a senha que você definiu e troca em **Trocar senha** (rodapé).

## Acesso do sócio
- **Supabase:** basta criar o usuário (passo 3). Não o convide como membro da organização ou do projeto no painel do Supabase: isso daria acesso administrativo ao banco.
- **GitHub:** só precisa ser colaborador se for mexer no código. Para usar o painel, o login do Supabase é suficiente.
- No plano gratuito do GitHub, o Pages exige repositório público. Tudo bem: os dados ficam protegidos pelo login e pelas regras do banco. Só não coloque senhas nem a chave secret no repositório.

## Como a sincronização funciona
- Só aparece na tela o que o servidor confirmou que salvou.
- Lançamentos do sócio aparecem em tempo real. Como rede de segurança, o painel relê tudo ao voltar para a aba, quando a internet volta e a cada 60 segundos.
- Se vocês editarem o mesmo registro ao mesmo tempo, quem salvar depois recebe um aviso em vez de sobrescrever o outro.
- Clicar duas vezes ou tentar salvar de novo depois de uma falha não duplica o lançamento.
- Sem internet, os lançamentos ficam bloqueados (em vez de se perderem) e os dados já carregados continuam na tela.
- Rodapé: situação da conexão e data/hora da última atualização dos dados (horário de Brasília), com o e-mail de quem alterou.

## Cuidados
- **Plano gratuito do Supabase:** o projeto pausa após 1 semana com pouca atividade e não faz backup automático. Se pausar, restaure pelo painel do Supabase (*Restore project*; os dados ficam guardados por até 1 ano). O plano Pro nunca pausa.
- **Backup:** o botão *Backup*, no rodapé, baixa todos os dados em um arquivo. Vale baixar de vez em quando.
- **Apagar:** o painel não apaga registros. Correções são feitas editando. Tudo o que muda fica registrado na tabela `auditoria` (quem, quando, antes e depois).
- **Atualizar o painel:** troque só o `index.html`. O `config.js` continua o mesmo.
