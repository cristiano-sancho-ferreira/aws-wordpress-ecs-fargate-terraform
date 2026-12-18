# Instalação WordPress local

Como preparar seu sistema, garantindo que o Docker Desktop esteja instalado e em execução.
As etapas essenciais para criar uma pasta de projeto e o arquivo fundamental `compose.yml`.
Explicação detalhada do arquivo `compose.yml`, incluindo a definição de serviços para o MySQL (banco de dados) e o WordPress.
Compreensão de variáveis ​​de ambiente e persistência de volumes, tanto para o banco de dados quanto para os dados do WordPress.
Execução do comando `docker compose up` para baixar as imagens e configurar os contêineres.
Verificação da instalação bem-sucedida das imagens do WordPress e do MySQL, bem como da execução dos contêineres no Docker Desktop.
Acesso e conclusão da instalação do WordPress por meio do seu navegador.
Acesso ao painel administrativo do WordPress e exploração da interface pública (front-end) do seu novo site local.
Como interromper e reiniciar os contêineres do WordPress e do banco de dados sempre que necessário.


Abra o terminal e digite
- docker compose up

lista docker executando
- docker ps

http://localhost:8080/wp-login.php
admin nova_senha


fonte: https://www.youtube.com/watch?v=ABYElu6ZDTM