#!/bin/bash
set -x
echo > /tmp/alerta.txt
#####################################################################################################
#                                                                                                   #
#                                           --- banco.sh ---                                        #
#                                                                                                   #
#   Autor: Tiago Gonzalez Strugulski _ Shaolin Central de Servicos                                  #
#                                                                                                   #
#   Data de Criacao: 27/02/2020                                                                     #
#                                                                                                   #
#   Descricao: Script de Automacao para colocar o banco e servicos no ar para a Rede PANVEL         #
#                                                                                                   #
#   Diretorio: /etc/init.d/banco.sh                                                                 #
#                                                                                                   #
#   Alteracoes:                                                                                     #
#              05/04/2020 - Banco Oracle                                                            #
#              24/03/2022 - Backend                                                                 #
#                         - Assinadores e Comunicadores                                             #
#              30/01/2023 - Invoice                                                                 #
#                                                                                                   #
#####################################################################################################

echo -e " ================================================================= \n">> /tmp/logshaolin.txt

#--tempo estimado apos o sitema iniciar
tempo=$(date "+%Y-%b-%d %H:%M:%S") # 
#--Parametros das Variaveis usados no Script
SERVER=${HOSTNAME} #Identifica o hostname aonde o script esta rodando
FILIAL=$(echo ${ORACLE_SID} | cut -c 4-6) #Filial onde foi rodado
IP=${IP_ADDR} #10.x.xx.41 ou 42 Ip cadastrado
IPLOCAL=$(echo ${IP_ADDR} | cut -d "." -f2,3) #seta a filial ex: 10.x.xx.xx - (x.xx)
UF=$(grep 'UF=' /NFCE/sistemanfe/nfe.ini |cut -d'=' -f2)

#--Paramentros para Envio de E-mail
MENSAGEM="/tmp/alerta.txt"
EMAIL="pv${FILIAL}@automacao.com.br"
DESTINATARIO="tgonzalez@grupopanvel.com.br"

echo -e " $tempo - Iniciou o Script" >> /tmp/logshaolin.txt

BANCO(){
echo -e  " $tempo - Inicia Banco" >> /tmp/logshaolin.txt
su - oracle /usr/dimedbin/StartupOracle >> /tmp/alerta.txt
sleep 60
}

SERVICOS(){
echo -e " $tempo - Inicia servicos" >> /tmp/logshaolin.txt

# INVOICE
/etc/init.d/invoice-service-backend stop 2>> /dev/null
/etc/init.d/invoice-service-backend start 2>> /dev/null

# OMNI BACKEND
/etc/init.d/omnipdv-backend stop 2>> /dev/null
/etc/init.d/omnipdv-backend start 2>> /dev/null

# NGINX
/etc/init.d/nginx stop 2>> /dev/null
/etc/init.d/nginx start 2>> /dev/null

#assinadores
/etc/init.d/passinadorphwC stop 2>> /dev/null
/etc/init.d/passinadorphwC start 2>> /dev/null
/etc/init.d/passinadorphwN stop 2>> /dev/null
/etc/init.d/passinadorphwN start 2>> /dev/null

#comunicadores
/etc/init.d/PComunicadorC stop 2>> /dev/null
/etc/init.d/PComunicadorC start 2>> /dev/null
/etc/init.d/PComunicadorN stop 2>> /dev/null
/etc/init.d/PComunicadorN start 2>> /dev/null

#MonitorSat
if [[ "$UF" =~ ^(SP)$ ]]; then

sudo service monitorsat stop 2>> /dev/null
sudo service monitorsat start 2>> /dev/null

fi

}

STATUS(){
echo " $tempo - Verifica Status" >> /tmp/logshaolin.txt

# VERIFICA SERVICO INVOICE
invoice=$(/etc/init.d/invoice-service-backend status | grep -E "Not running|Already running|Running")
echo -e " = Servico INVOICE = ${invoice}" >> /tmp/alerta.txt

# VERIFICA STATUS DO OMNIBACKEND
omniback=$(/etc/init.d/omnipdv-backend status | grep -E "Not running|Already running|Running")
echo -e " = Servico OMNI = ${omniback} " >> /tmp/alerta.txt
sleep 1

# VRIFICA O SERVICO NGINX
NGX=$(/etc/init.d/nginx status | awk '{printf $5}')
echo -e " = Servico NGINX = ${NGX} " >> /tmp/alerta.txt
sleep 1

# VERIFICA STATUS DOS ASSINADORES
ASC=$(/etc/init.d/passinadorphwC status | awk '{print $5}') >> /tmp/alerta.txt
echo -e " = Servico ASSINADOR COMUM = ${ASC} " >> /tmp/alerta.txt
ASN=$(/etc/init.d/passinadorphwN status | awk '{print $5}') >> /tmp/alerta.txt
echo -e " = Servico ASSINADOR ON-LINE = ${ASN} " >> /tmp/alerta.txt
sleep 1

# VERIFICA STATUS COMUNICADORES
PCC=$(/etc/init.d/PComunicadorC status | awk '{print $5}') >> /tmp/alerta.txt
echo -e " = Servico COMUNICADOR COMUM = ${PCC} " >> /tmp/alerta.txt
sleep 1
PNC=$(/etc/init.d/PComunicadorN status | awk '{print $5}') >> /tmp/alerta.txt
echo -e " = Servico COMUNICADOR ON-LINE = ${PNC} " >> /tmp/alerta.txt

}

Envia-email(){
echo -e " $tempo - envia e-mail" >> /tmp/logshaolin.txt
/usr/dimedbin/SendMail "${DESTINATARIO}" "${EMAIL}" "ALERT: ${SERVER} - ${UF} " ${MENSAGEM}

}

#Envia-email)|tee -a /tmp/alerta.txt

case ${SERVER} in 

 phw${FILIAL}001)
 
 echo -e "O Server ${SERVER} teve uma interrupcao de energia ou foi reiniciado\n" >> /tmp/alerta.txt

 if [ ${IP} = 10.${IPLOCAL}.40 ];then

 echo -e " Iniciando procedimento para subir o Banco e Servicos na Filial: ${FILIAL} " >> /tmp/alerta.txt
 
 BANCO

 echo -e " Iniciando procedimento para subir servicos " >> /tmp/alerta.txt

 SERVICOS
 STATUS
 Envia-email|tee -a /tmp/alerta.txt

 else

 echo -e " O IP ${IP} do SERVER: ${SERVER} esta Diferente de 40 Banco e servicos Nao Iniciados " >> /tmp/alerta.txt

 fi

 ;;
  
 phw${FILIAL}002)
 
 ipvirtual=$(ifconfig | grep -o 10.${IPLOCAL}.40)
 
 echo -e " == A Estacao de Backup ${SERVER} teve uma interrupcao de energia ou foi reiniciado == \n" >> /tmp/alerta.txt

 if [ -z ${ipvirtual} ];then

 echo
 echo -e "\t Ip Virtual NAO CONFIGURADO  \n" >> /tmp/alerta.txt
 echo

 Envia-email|tee -a /tmp/alerta.txt

 elif [ ${ipvirtual} = 10.${IPLOCAL}.40 ];then
 
 echo -e " == Iniciando Banco de BACKUP na Maquina: ${server} == \n" >> /tmp/alerta.txt
 BANCO
 
 echo -e " == Iniciando procedimento para subir servicos \n" >> /tmp/alerta.txt
 SERVICOS
 STATUS
 Envia-email|tee -a /tmp/alerta.txt

 else 

 echo " == O IP Virtual nao foi encontrado na Maquina: ${server} Banco e servicos nao foram iniciados ==  " >> /tmp/alerta.txt
 Envia-email|tee -a /tmp/alerta.txt

 fi 
 ;;
 

 phw${FILIAL}tst)
 
# phw${FILIAL}012tst)
 ipvirtual=$(ifconfig | grep -o 10.${IPLOCAL}.80)

 echo -e " $tempo - Iniciou a funcao phw${FILIAL}tst" >> /tmp/logshaolin.txt
 # echo "Server ${FILIAL} de teste"  >> /tmp/alerta.txt

 echo -e "\t O Server ${SERVER} teve uma interrupcao de energia ou foi reiniciado \n" >> /tmp/alerta.txt

 if [ -z ${ipvirtual} ];then

 echo
 echo -e "\t Ip Virtual NAO CONFIGURADO  \n" >> /tmp/alerta.txt
 echo

 Envia-email|tee -a /tmp/alerta.txt

 elif [ ${ipvirtual} = 10.${IPLOCAL}.80 ];then
 
 echo -e " ${tempo} - Validou o IP ${IP} " >> /tmp/logshaolin.txt
 echo -e " Iniciando procedimento para subir o Banco de back-up da Filial ${FILIAL} - ${tempo}" >> /tmp/alerta.txt

 BANCO

 echo -e " Iniciando procedimento para subir servicos " >> /tmp/alerta.txt

 SERVICOS
 STATUS
 Envia-email|tee -a /tmp/alerta.txt

 else

   echo
   echo -e " ${tempo} - O IP ${IP} do SERVER ${SERVER} esta Diferente de 40 Banco e servicos Nao foram Iniciados " >> /tmp/alerta.txt
   echo
   Envia-email|tee -a /tmp/alerta.txt

 fi
 echo -e " ${tempo} - Fim do Scripzera \n" >> /tmp/logshaolin.txt
 ;; 

 esac

echo -e " ================================================================= \n" >> /tmp/logshaolin.txt
