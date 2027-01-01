#!/usr/bin/zsh

# loading coloring message
. $HOME/dotfiles/coloredMessage.sh

export LOCAL_DOCKER_IP=$(docker network inspect bridge --format='{{index .IPAM.Config 0 "Gateway"}}')
export USE_GKE_GCLOUD_AUTH_PLUGIN=True
export PUPPETEER_SKIP_CHROMIUM_DOWNLOAD=true

alias elasticreset='artisan elasticsearch:delete && artisan elasticsearch:rebuild'
alias seedocs='artisan db:seed --class DocumentsSeeder && elasticreset'
alias fredseeder='artisan db:seed --class FredSeeder'
alias actualGcloud='gcloud config configurations activate actual'
alias ninadecrypt='docker compose -f /home/fred/Projects/nina/docker/docker-compose.yml -p nina run tools gpg --quiet --batch --yes --decrypt --output app/app/.env.ci app/app/.env.ci.gpg'
alias ninaencrypt='docker compose -f /home/fred/Projects/nina/docker/docker-compose.yml -p nina run tools gpg --symmetric --cipher-algo AES256 app/app/.env.ci'

#
#-------------------------------------------------------------------------
# functions
#-------------------------------------------------------------------------
#
function rebuildLucieTestingIfNeeded() {
    dblucielocal -e "create database if not exists actual_testing;" >/dev/null 2>&1
    comment "actual_testing ✅"
}

function rebuildNinaDbIfNeeded() {
    dbnina -e "create database if not exists synchro_rh;" >/dev/null 2>&1
    comment "synchro_rh ✅"
}

function rebuildNinaTestingIfNeeded() {
    dbninamem -e "drop database nina_testing;create database if not exists nina_testing;" >/dev/null 2>&1
    comment "nina_testing ✅"
}

function mk(){
    if inNina; then
        make --directory ${NINA_PATH} $@
    fi
    return
}

function tests() {
    if inLucie; then
        rebuildLucieTestingIfNeeded
    elif inNina; then
        rebuildNinaTestingIfNeeded
    fi

    local executablePath='vendor/bin/phpunit'

    if ! dockerFileExists $executablePath; then
        error "There is no ${executablePath} by there."
        return 1
    fi

    # get the command to access container
    local dockerPrefix=$(getDockerPrefix)
    local commandToRun="${dockerPrefix}${executablePath} --display-incomplete --display-deprecations --display-phpunit-deprecations $@"
    comment $commandToRun
    eval $commandToRun
}

function eodurl() {
    if [ -z $EOD_PASSWORD ]; then
        error 'EOD_PASSWORD is empty. You should export it somewhere'
        error 'IE : export EOD_PASSWORD=<PASSWORD>'
        return 1
    fi

    local branchName=$1
    if [ -z $branchName ]; then
        warning 'Usage : eodurl <BRANCH_NAME> (ie : eodurl T1-684-jobboard-email)'
        return 1
    fi

    echo "https://actual:${EOD_PASSWORD}@${branchName}.eodv2.groupeactual.io/lucie"
}

function gcloudActual() {
    gcloud config configurations activate actual
}

function pushluciepp() {
    local branchName=$1
    if [ -z $branchName ]; then
        warning 'Usage : pushluciepp <BRANCH_NAME> (ie : pushluciepp s21-17)'
        return 1
    fi

    actualGcloud
    gcloud config set project eactual-preprod

    rungGcloudTriggersWithBranch $branchName
}

function isRunning() {
    local program=$1
    pgrep $program >/dev/null 2>&1
    if [ $? -eq 0 ]; then
        true
    else
        false
    fi
}

function passninapp() {
    local ninaEnvPath='/home/fred/Projects/infra/env_vars/nina-preprod-77a8'
    local ninaEnvFile="$ninaEnvPath/env_vars"
    if [[ ! -e $ninaEnvFile ]]; then
        echo "nina env file does not exist, refreshing ..."
        cd $ninaEnvPath && git pull && make decrypt
    fi
    echo "nina preprod db password is ... "
    cat $ninaEnvFile | grep DB_PASSWORD | cut -d'=' -f2
}

function passninadev() {
    local ninaEnvPath='/home/fred/Projects/infra/env_vars/nina-dev-a593'
    local ninaEnvFile="$ninaEnvPath/env_vars"
    if [[ ! -e $ninaEnvFile ]]; then
        echo "nina env file does not exist, refreshing ..."
        cd $ninaEnvPath && git pull && make decrypt
    fi
    echo "nina dev db password is ... "
    cat $ninaEnvFile | grep DB_PASSWORD | cut -d'=' -f2
}

function sshninadev() {
    _sshCommander mutualise-dev mutualise-dev-db42 nina-dev actual-dev
}

function sshveradev() {
    _sshCommander mutualise-dev mutualise-dev-db42 vera-dev actual-dev
}

function sshveraprod() {
    _sshCommander mutualise-prod mutualise-prod-f414 vera-prod actual-prod
}

function sshninaeod() {
    local branchName=$1
    if [ -z $branchName ]; then
        warning 'Usage : sshninaeod <BRANCH_NAME> (ie : sshninaeod TASK-5237-updating-anael-contracts)'
        warning '   check : kubectl get ns'
        return 1
    fi
    _sshCommander eod mutualise-dev-db42 "nina-${branchName:l}" actual-dev
}

function _startShoot() {
    SSH_ASKPASS=$HOME/dotfiles/bin/oslogin-askpass SSH_ASKPASS_REQUIRE=force sshoot start $1
}

function _restartShoot() {
    sshoot stop $1 >/dev/null 2>&1
    _startShoot $1
}

function runshootdev() {
    _restartShoot actual-dev
}

function runshootpp() {
    _restartShoot actual-preprod
}

function runshootprod() {
    _restartShoot actual-prod
}

alias sshootdev=runshootdev
alias sshootpp=runshootpp
alias sshootprod=runshootprod

function _ensureShoot() {
    local profile=$1
    if ! sshoot is-running $profile >/dev/null 2>&1; then
        comment "starting shoot ${profile} ..."
        _startShoot $profile
    fi
}

# `sshoot is-running` ne teste qu'un pid : après une veille ou une coupure ssh le
# process sshuttle survit alors que le tunnel est mort. Comme sshuttle accepte la
# connexion tcp localement avant de la router, kubectl ne reçoit jamais d'erreur et
# attend indéfiniment : on interroge donc l'API server avec un timeout explicite.
function _apiServerReachable() {
    kubectl get --raw=/version --request-timeout=5s >/dev/null 2>&1
}

function _waitForApiServer() {
    local tries=${1:-1} i
    for i in {1..$tries}; do
        _apiServerReachable && return 0
        ((i < tries)) && sleep 2
    done
    return 1
}

function _sshCommander() {
    local cluster=$1 project=$2 namespace=$3 profile=$4
    local zone=${5:-europe-west9-a}

    _ensureShoot $profile
    gcloud container clusters get-credentials $cluster --zone $zone --project $project --internal-ip || return 1

    if ! _waitForApiServer; then
        warning "tunnel ${profile} injoignable, redémarrage du shoot ..."
        sshoot stop $profile >/dev/null 2>&1
        _startShoot $profile || return 1
        if ! _waitForApiServer 3; then
            error "API server toujours injoignable via ${profile}"
            return 1
        fi
    fi

    # Attend que le pod soit prêt
    local commander="" i
    for i in {1..15}; do
        commander=$(kubectl get pods -n $namespace --request-timeout=10s 2>/dev/null | grep commander | grep Running | awk '{print $1}')
        [[ -n $commander ]] && break
        sleep 1
    done

    if [[ -z $commander ]]; then
        error "commander pod introuvable dans ${namespace} (tunnel pas prêt ou pod absent)"
        return 1
    fi

    # Injecte des alias dans le pod éphémère : on écrit un rcfile temporaire,
    # on source la conf existante (prompt, etc.), puis on ajoute nos alias.
    kubectl exec -it $commander -n $namespace -- /bin/bash -c '
cat > /tmp/.commanderrc <<"RCEOF"
[ -f /etc/profile ] && . /etc/profile
[ -f ~/.bashrc ] && . ~/.bashrc
alias l="ls -lsa --color=auto"
alias ll="ls -l --color=auto"
alias la="ls -A --color=auto"
RCEOF
exec bash --rcfile /tmp/.commanderrc -i'
}

function sshninapp() {
    _sshCommander mutualise-preprod mutualise-preprod-c51e nina-preprod actual-preprod
}

function sshninaprod() {
    _sshCommander mutualise-prod mutualise-prod-f414 nina-prod actual-prod
}

function sshecdev() {
    _sshCommander mutualise-dev mutualise-dev-db42 espace-client-dev actual-dev
}

function sshecpp() {
    _sshCommander mutualise-preprod mutualise-preprod-c51e espace-client-preprod actual-preprod
}

function sshecprod() {
    _sshCommander mutualise-prod mutualise-prod-f414 espace-client-prod actual-prod
}

function pushninadev() {
    local branchName=$1
    pushnina dev ${branchName}
}

function pushninapp() {
    local branchName=$1
    pushnina preprod ${branchName}
}

function pushnina() {
    if [[ $# -ne 2 ]]; then
        warning 'Usage : pushnina <ENVIRONMENT> <BRANCH_NAME> (ie : pushnina dev CHEW-29-ftp-pixid )'
        return 1
    fi
    _pushCloudbuildApp nina $1 $2
}

function pushecdev() {
    local branchName=$1
    pushec dev ${branchName}
}

function pushecpp() {
    local branchName=$1
    pushec preprod ${branchName}
}

function pushec() {
    if [[ $# -ne 2 ]]; then
        warning 'Usage : pushec <ENVIRONMENT> <BRANCH_NAME> (ie : pushec dev CHEW-29-ftp-pixid )'
        return 1
    fi
    _pushCloudbuildApp espace-client $1 $2
}

# lance les triggers deploy-front et deploy-k8s-cloudrun du projet gcloud <app>-<env> sur une branche
function _pushCloudbuildApp() {
    local app=$1
    local environment=$2
    local branchName=$3
    local gcloudEnv
    local triggerNamesToRun="deploy-front deploy-k8s-cloudrun"

    case $environment in
    "dev") gcloudEnv="${app}-dev" ;;
    "preprod" | "pp") gcloudEnv="${app}-preprod" ;;
    *)
        warning "environment ${environment} is unknown should be dev, preprod or pp"
        return 1
        ;;
    esac

    # recuperer le project id (ie : nina-preprod-c51e)
    local projectId=$(gcloud projects list --format='value(projectId)' --filter="name=${gcloudEnv}")
    if [ -z $projectId ]; then
        warning "gcloud project ${gcloudEnv} cannot be found"
        return 1
    fi

    echo "projectId : $projectId"
    # specifier le projet courant
    gcloud config set project $projectId

    # recuperer les triggers
    output=$(gcloud builds triggers list --region=europe-west9 --format=json)

    # recuperer les noms et id des triggers
    echo "$output" | jq -r '.[] | "\(.id) \(.name)"' | while IFS= read -r line; do
        triggerId=$(echo "$line" | awk '{print $1}')
        triggerName=$(echo "$line" | awk '{print $2}')

        # si c'est un trigger à deploy
        if in_array $triggerName $triggerNamesToRun; then
            echo "=====> Running trigger ${triggerName} ($triggerId) with branch ${branchName} on ${gcloudEnv} <====="
            gcloud builds triggers run $triggerId --branch $branchName --region=europe-west9
        fi
    done
}

function pushluciedev() {
    local branchName=$1
    if [ -z $branchName ]; then
        warning 'Usage : pushluciedev <BRANCH_NAME> (ie : pushluciedev s21-17)'
        return 1
    fi

    actualGcloud
    gcloud config set project eactual-215607

    triggersToRun="k8s-jobs lucie-web-cloudrun"
    rungGcloudTriggersWithBranch $branchName $triggersToRun
}

function pushlucieeod() {
    local branchName=$1
    if [ -z $branchName ]; then
        warning 'Usage : pushluciedeod <BRANCH_NAME> (ie : pushluciedev s21-17)'
        return 1
    fi

    actualGcloud
    gcloud config set project eactual-215607
    triggersToRun="k8s-jobs-ondemand-manuel"
    rungGcloudTriggersWithBranch $branchName $triggersToRun
}

function rungGcloudTriggersWithBranch() {
    local branchName=$1
    if [[ -z $branchName ]]; then
        error 'rungGcloudTriggersWithBranch expects the branch name to be non empty'
        return 1
    fi

    local triggerNamesToRun=$2
    if [[ -z $triggerNamesToRun ]]; then
        error 'rungGcloudTriggersWithBranch expects the triggers to run non being empty'
        return 1
    fi

    actualGcloud
    local output=$(gcloud beta builds triggers list)
    local triggerName=''
    local triggerId=''
    echo $output | while read line; do
        local key=$(echo $line | cut -sd':' -f 1)
        local value=$(echo $line | cut -sd':' -f 2)
        # trimming
        value=${value// /}

        if [[ $key = 'name' ]]; then
            triggerName=${value}
        fi

        if [[ $key = 'id' ]]; then
            triggerId=${value}
        fi

        # it s a new line => new item to come
        # let s process the one we finished
        if [[ -z $key ]] && [[ -z $value ]] && in_array $triggerName $triggerNamesToRun; then
            # it s a trigger to run
            runTriggerWithGoodNameOnly "${triggerName}" "${triggerId}" "${branchName}"

            # then we reset trigger name and id
            triggerName=''
            triggerId=''
        fi
    done
    if in_array $triggerName $triggerNamesToRun; then
        # we dont forget the last line
        runTriggerWithGoodNameOnly "${triggerName}" "${triggerId}" "${branchName}"
    fi
}

function runTriggerWithGoodNameOnly() {
    local triggerName=$1
    local triggerId=$2
    local branchName=$3
    actualGcloud
    cmd="gcloud beta builds triggers run ${triggerId} --branch ${branchName}"
    comment "running : {$cmd} for $triggerName"
    eval $cmd
}

function luciedown() {
    make --directory ${LUCIE_FRONT_PATH:-$HOME/Projects/lucie-front} stop
    cd ${LUCIE_PATH}/..
    make down
}

function lucieup() {
    persodown
    ninadown
    logFile=${LUCIE_PATH}/storage/logs/laravel-$(date "+%Y-%m-%d").log
    touch $logFile && sudo chown www-data:fred $logFile
    cd ${LUCIE_PATH}/..
    make up
    luciefrontup
    cd ${LUCIE_PATH}
}

function luciefrontup() {
    local frontPath=${LUCIE_FRONT_PATH:-$HOME/Projects/lucie-front}
    comment "⬆️  lucie-front ⬆️"
    # évite un conflit sur le port 3000 si un conteneur traîne
    docker ps -q --filter "name=lucie-front-node-run" | xargs -r docker stop >/dev/null
    # équivalent de `make start` mais détaché : make start bloque le terminal (Vite au premier plan)
    local cid
    cid=$(PROJECT_NAME=lucie-front PROJECT_PORT=3000 GIT_ACCESS_TOKEN=${GITHUB_TOKEN} \
        docker compose -f ${frontPath}/docker/docker-compose.yml -p lucie-front \
        run --rm -d -p 127.0.0.1:3000:3000 node pnpm start) || { warning "lucie-front n'a pas démarré."; return 1; }
    comment "lucie-front ✅ http://localhost:3000 — logs : luciefrontlogs"
}

function luciefrontlogs() {
    local cid=$(docker ps -q --filter "name=lucie-front-node-run" | head -1)
    [[ -z $cid ]] && { warning "aucun conteneur lucie-front en cours."; return 1; }
    docker logs -f $cid
}

function lucierestart() {
    luciedown
    lucieup
}

function ninadbrefresh() {
    cd ${NINA_PATH} && artisan fred:dbrefresh
}

function ninadbreset() {
    docker volume rm -f nina_mysql-data
}

function ninaslipsfromuuid() {
    local uuid=$1
    if [ -z $uuid ]; then
        warning 'Usage : ninaslipsfromuuid <UUID> (ie : ninaslipsfromuuid 12345678-1234-1234-1234-123456789012)'
        return 1
    fi
    dbnina -e "select slips.timesheet_id, slips.anael_category_id, slips.type, slips.platform_category_code, slips.platform_category_label, slips.date, slips.quantity, slips.base_paid, slips.base_billed, slips.rate_paid, slips.rate_billed, slips.coefficient, slips.extra_data \
        from slips inner join timesheets on slips.timesheet_id=timesheets.id \
        where timesheets.uuid='${uuid}';"
}

function ninatimesheetfromuuid() {
    local uuid=$1
    if [ -z $uuid ]; then
        warning 'Usage : ninatimesheetfromuuid <UUID> (ie : ninatimesheetfromuuid 12345678-1234-1234-1234-123456789012)'
        return 1
    fi
    dbnina -e "select * \
        from timesheets \
        where timesheets.uuid='${uuid}';"
}

function veraup() {
    persodown
    scuddown
    luciedown
    
    cd ${VERA_PATH}
    make up    
}

function veradown() {
    cd ${VERA_PATH}
    make down
}


function ecup() {
    local ecPath=${EC_PATH:-$HOME/Projects/espace-client}
    persodown
    luciedown
    ninadown
    scuddown

    comment "⬆️  espace-client back ⬆️"
    make --directory ${ecPath}/back up || { warning "espace-client back n'a pas démarré."; return 1; }

    ecfrontup || return 1
    cd ${ecPath}
}

function ecfrontup() {
    local frontPath=${EC_PATH:-$HOME/Projects/espace-client}/front
    comment "⬆️  espace-client front ⬆️"
    # même token que lucie-front (celui de .project.env ne passe pas pour les dépôts git actualtysoft)
    local -a dc=(env PROJECT_NAME=espace-client PROJECT_PORT=3000 GIT_ACCESS_TOKEN=${GITHUB_TOKEN}
        docker compose -f ${frontPath}/docker/docker-compose.yml -p espace-client)
    # premier lancement : fichiers d'env + dépendances
    if [[ ! -d ${frontPath}/app/node_modules/.bin ]]; then
        make --directory ${frontPath} init >/dev/null
        $dc run --rm node pnpm install || { warning "pnpm install a échoué."; return 1; }
    fi
    # évite un conflit sur le port 3000 si un conteneur traîne
    docker ps -aq --filter "name=espace-client-node" | xargs -r docker rm -f >/dev/null
    # équivalent de `make front start` mais détaché : make start bloque le terminal (Vite au premier plan)
    local cid
    # Vite 6 bloque les hosts inconnus : autorise localhost.groupeactual.io sans toucher au vite.config du projet
    cid=$($dc run -d -p 127.0.0.1:3000:3000 -e __VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS=localhost.groupeactual.io node pnpm start) || { warning "espace-client front n'a pas démarré."; return 1; }
    # prestart (build du design system) peut prendre un moment : on attend que Vite réponde
    local scheme=http
    [[ -f ${frontPath}/app/certs/localhost.pem ]] && scheme=https
    local url=${scheme}://localhost.groupeactual.io:3000
    local i
    for i in {1..120}; do
        curl -sk -o /dev/null ${url} && { comment "espace-client front ✅ ${url}"; return 0; }
        if [[ $(docker inspect -f '{{.State.Running}}' ${cid}) != true ]]; then
            warning "le conteneur front s'est arrêté :"
            docker logs ${cid} 2>&1 | tail -20
            docker rm ${cid} >/dev/null
            return 1
        fi
        sleep 1
    done
    warning "Vite ne répond toujours pas sur ${url} — docker logs -f ${cid}"
}

function ecdown() {
    local ecPath=${EC_PATH:-$HOME/Projects/espace-client}
    docker ps -aq --filter "name=espace-client-node" | xargs -r docker rm -f >/dev/null
    make --directory ${ecPath}/back down
}

function ninaup() {
    persodown
    luciedown
    scuddown

    # config for pulling from europe-docker.pkg.dev
    cat ~/.docker/config.json | grep "europe-docker.pkg.dev" >/dev/null
    if [ $? != 0 ]; then
        gcloud auth configure-docker europe-docker.pkg.dev
    fi

    docker network inspect actual-network >/dev/null 2>&1
    if [ $? != 0 ]; then
        docker network create actual-network
    fi
    docker compose -f ${NINA_PATH}/docker/docker-compose.yml -p nina --env-file=${NINA_PATH}/.env up -d
    if [ $? != 0 ]; then
        warning "command has failed."
        return
    fi
    cd ${NINA_PATH}
    rebuildNinaDbIfNeeded
    docker ps -a
}

function ninarestart() {
    ninadown
    ninaup
}

function ninastart() {
    cd ${NINA_PATH}/front
    docker compose -f docker/docker-compose.yml -p nina run --rm -p 127.0.0.1:3000:3000 node pnpm start
}

function ninadown() {
    docker compose -f ${NINA_PATH}/front/docker/docker-compose.yml -p nina down --remove-orphans
}

function scudup() {
    cd ${SCUD_PATH} && make up
}


function scuddown() {
    docker compose -f ${SCUD_PATH}/build/docker-compose.yml -p scud down --remove-orphans
}

function dacup() {
    persodown
    cd ${DAC_PATH} && docker compose --env-file .env -f docker/docker-compose.yml -p demande-acompte up -d
}

function dacdown() {
    cd ${DAC_PATH} && docker compose --env-file .env -f docker/docker-compose.yml -p demande-acompte down --remove-orphans
}

function atlasclear() {
    if inNina; then
        find ${NINA_PATH}/app/storage/app/atlas/ -type f -name '*.csv' -exec rm -fv {} \;
    else
        warning "ONLY NINA FOR NOW"
    fi
}

function atlasdown() {
    cd ${ATLAS_PATH} && make up
}

function atlasdown() {
    cd ${ATLAS_PATH} && make down
}

function anaelup() {
    persodown
    cd ${ANAEL_PATH} && make up
}

function anaeldown() {
    cd ${ANAEL_PATH} && make down
}

function actualdown() {
    comment "⬇️  actual ⬇️"
    ninadown
    luciedown
    dacdown
    anaeldown
    atlasdown
    scuddown
    veradown
}

function persoup() {
    comment "⬆️  perso ⬆️"
    actualdown
    docker network inspect local >/dev/null 2>&1
    if [ $? != 0 ]; then
        docker network create local
    fi
    mysqlup
    phpmyadminup
    mailup
    memorymysqlup
}

function kube() {
    local namespace=$1
    if [ -z $namespace ]; then
        warning 'Usage : kube <namespace> (ie : eodurl T1-684-jobboard-email)'
        return 1
    fi

    kubectl cp ~/dotfiles/.miniBashrc commander:/root/.fredt_aliases --namespace=$namespace
    if [ $? != 0 ]; then
        error "copying minibash on kube pod $namespace has failed."
        return 1
    fi

    kubectl exec -it -n "$namespace" commander -- bash -c "source /root/.fredt_aliases && bash"
    return 0
}

# Signature AMO de l'extension fresh-bridge (clés dans ~/.config/amo/keys.env, hors dépôt)
alias fresh-sign='(cd ~/Projects/fresh-bridge && source ~/.config/amo/keys.env && npx web-ext sign --channel=unlisted --source-dir=extension --artifacts-dir=web-ext-artifacts)'

# Lance Claude Code sur la skill /support (args : capture, URL ou numéro du ticket)
# --force : ne pas attendre les 10 à 25 minutes après le dernier ticket résolu
sup() {
  local -a args=("${(@)argv:#--force}")
  cd ~/Projects/support || return
  (( ${#args} < $# )) || fresh attendre || return
  claude "/support ${args[*]}"
}
