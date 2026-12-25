#!/usr/bin/env bash
# Deja un simulador recién creado sin los servicios de iOS que Yala no usa. Va ANTES de su primer arranque.
#
#   bash qa/scripts/ci-simulador-aligerar.sh <udid>
#
# POR QUÉ (2026-12-24, YAL-738). Un simulador nuevo pasa sus primeros minutos dibujando los fondos y los
# widgets de todas las apps de Apple, e indexando para Siri, Salud, Noticias… Medido en la Mini con iOS 27.2:
# ~300 procesos y más de 460 s de CPU en el primer minuto y medio; con esta lista, ~100 procesos, 50 s y luego
# nada. El runner de GitHub (3 núcleos, 7,5 GB) lo pagaba durante TODA la corrida: carga de 150-600, la memoria
# en el compresor, 8 min hasta la primera prueba, y ni dos simuladores a la vez cabían.
#
# QUÉ NO SE TOCA: lo que Yala o sus pruebas pueden usar (StoreKit y App Store, llavero, avisos, iCloud y
# CloudKit, Spotlight, fotos, calendario, contactos, ubicación, tareas en segundo plano, App Intents).
# Lo piden los unit (`SIM_ALIGERAR=1` en `ci-simulador-fondo.sh`) y UNA tanda de la interfaz (YAL-769: «UNA TANDA CON
# EL SIMULADOR ALIGERADO» en `qa.yml`); las otras tandas corren con el iOS entero.
#
# TRES SERVICIOS QUE PARECEN SOBRAR Y NO (medido uno a uno): sin `nanoregistryd`, `simctl bootstatus` no termina
# nunca; sin `sleepd`, `mobiletimerd` y SpringBoard se reintentan sin parar (peor que no aligerar); y sin
# `PosterBoard` no se ha medido que SpringBoard aguante. Al añadir uno, arranca un simulador NUEVO y mira que
# `bootstatus` acabe y que `ps` se quede quieto al minuto.
#
# CÓMO. `simctl spawn … launchctl disable` funciona, pero son ~4 s por servicio y con el simulador ya arrancado,
# y `simctl boot --disabledJob` no hace nada en iOS 27.2 (medido). Se escribe el fichero donde CoreSimulator
# guarda esa lista, que `launchd_sim` lee al arrancar. Si un Xcode futuro lo mueve, el simulador arranca entero,
# como antes: solo se pierde tiempo. Por eso aquí un fallo avisa y sale 0.
#
# Variables para el banco: SIM_VAR_TMP (/private/var/tmp). Banco: qa/scripts/ci-simulador-fondo-test.sh
set -uo pipefail

SERVICIOS="
  chronod contacts.postersyncd photosface healthappd healthd healthcontentd healthrecordsd
  healtheventsd finhealthd fitcore fitcore.session fitnesscoachingd fitnessintelligenced
  activityawardsd activitysharingd newsd weatherd tipsd homed homeeventsd remindd email.maild
  exchangesyncd icloudmailagent mobilenotes.datastore bookdatastored musicd medialibraryd
  mediaartworkd shazamd shazameventsd voicebankingd financed printbandservice assistantd
  assistant_service assistant_cdmd siriinferenced siriknowledged siri.context.service
  siri.acousticsignature sirittsd corespeechd intelligenceplatformd intelligenceflowd
  intelligencecontextd intelligencetasksd knowledgeconstructiond suggestd proactiveeventtrackerd
  generativeexperiencesd imageplaygroundd modelcatalogd modelmanagerd mlhostd mlruntimed
  GenerativeFunctions.agentstored callintelligenced textunderstandingd biomed biomesyncd peopled
  relatived geoanalyticsd mediaanalysisd mediaanalysisd.service photoanalysisd cloudphotod
  mediastream.mstreamd assetsd.nebulad nanobackupd nanoprefsyncd.2 nanoregistrylaunchd
  nanotimekitcompaniond companiond wcd rapportd sharingd sharing.airdropui tvremoted carkitd gamed
  gamesaved GameController.gamecontrollerd gamecontroller.ConfigService amsengagementd ap.adprivacyd
  ap.promotedcontentd appstorecomponentsd merchantd mobileassetd assetsubscriptiond triald
  translationd Maps.geocorrectiond Maps.mapspushd Maps.mapssyncd maps.destinationd navd routined
  findmy.findmylocated imcore.imtransferagent imdpersistence.IMDPersistenceAgent
  facetimemessagestored messagesescrowd telephonyutilities.callservicesd avconferenced
  imautomatichistorydeletionagent ScreenTimeAgent ScreenTimeSettingsAgent UsageTrackingAgent
  FamilyControlsAgent ManagedSettingsAgent familycircled familynotification askt asktod
  Safari.History Safari.SafeBrowsing.Service Safari.passwordbreachd SafariBookmarksSyncAgent
  WebBookmarks.webbookmarksd webkit.webpushd safarifetcherd StatusKitAgent sosd safetycheckd
  sensorkitd videosubscriptionsd avatarsd stickersd parsecd parsec-fbf spotlightknowledged
  spotlightknowledged.updater businessservicesd
"

UDID="${1:-}"
[ -n "$UDID" ] || { echo "uso: $0 <udid>" >&2; exit 2; }
DIR="${SIM_VAR_TMP:-/private/var/tmp}/com.apple.CoreSimulator.SimDevice.$UDID"

escribir() {
  local s
  # 700 es el permiso con el que CoreSimulator crea esta carpeta.
  mkdir -p "$DIR" && chmod 700 "$DIR" || return 1
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
    echo '<plist version="1.0"><dict>'
    for s in $SERVICIOS; do echo "<key>com.apple.$s</key><true/>"; done
    echo '</dict></plist>'
  } > "$DIR/disabled.plist"
}

if escribir; then
  echo "ci-simulador-aligerar: $(echo "$SERVICIOS" | wc -w | tr -d ' ') servicios apagados en $UDID"
else
  echo "::warning title=Simulador sin aligerar::No pude escribir en $DIR: correrá con el iOS entero, más lento."
fi
exit 0
