# 공통 리소스 사용 현황 (자동 생성)

`python3 -I scripts/check-shared-resources.py --write`로 만든다. 손으로 고치지 않는다.

- 번역 키가 코드에 문자열로 그대로 나오는지만 본다. 여기서 "–"인 키도 코드에서 조합한 이름으로 쓰일 수 있다(예: 상태 이름을 붙여 만드는 키).
- 사용 여부가 확실하지 않은 키는 삭제하지 않는다.

| 키 | FR | macOS/iOS | Android | Linux | Windows |
|---|---|---|---|---|---|
| `addrLocal` | Enregistrée uniquement sur cet appareil. | ✓ | ✓ | ✓ | ✓ |
| `alight` | Descente | ✓ | ✓ | ✓ | ✓ |
| `appName` | Métro Pocket | ✓ | – | ✓ | ✓ |
| `arrival` | Arrivée | ✓ | ✓ | ✓ | ✓ |
| `arrivalHome` | Arrivée prévue | ✓ | ✓ | ✓ | ✓ |
| `b_DEADLINE_PASSED` | Vérifie ton trajet. | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `b_IDLE` | Tu as le temps ! | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `b_MISSED` | Dernier trajet manqué. | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `b_READY` | Prépare-toi ! | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `b_RUN` | Pars maintenant ! | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `b_UNKNOWN` | J’attends les infos… | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `board` | Montée | ✓ | ✓ | ✓ | ✓ |
| `catchNo` | Trop tard | ✓ | ✓ | ✓ | ✓ |
| `catchOk` | Attrapable | ✓ | ✓ | ✓ | ✓ |
| `catchRule` | Attrapable = marche + {m} min de marge. | ✓ | ✓ | ✓ | ✓ |
| `catchTight` | Juste | ✓ | ✓ | ✓ | ✓ |
| `compact` | Mode compact | ✓ | – | – | – |
| `d_DEADLINE_PASSED` | Le départ conseillé est passé, mais le d | ✓ | ✓ | ✓ | ✓ |
| `d_MISSED` | Le dernier trajet est parti. Plus aucun  | ✓ | ✓ | ✓ | ✓ |
| `d_UNKNOWN` | Données manquantes : aucune heure n’est  | ✓ | ✓ | ✓ | ✓ |
| `dataDemo` | DEMO : horaires fictifs | ✓ | ✓ | ✓ | ✓ |
| `dataSrc` | Source des données | ✓ | ✓ | ✓ | ✓ |
| `demo` | DEMO | ✓ | ✓ | ✓ | ✓ |
| `demoClockPaused` | Horloge DEMO : en pause | ✓ | ✓ | ✓ | ✓ |
| `demoClockRunning` | Horloge DEMO : en marche | ✓ | ✓ | ✓ | ✓ |
| `demoData` | Données fictives (DEMO) | ✓ | ✓ | ✓ | ✓ |
| `demoSituations` | Situations | ✓ | ✓ | ✓ | ✓ |
| `demoStates` | États de Mochi | ✓ | ✓ | ✓ | ✓ |
| `demoTools` | Outils de démo | ✓ | ✓ | ✓ | ✓ |
| `demoToolsHint` | Pour la vérification : change le scénari | ✓ | ✓ | ✓ | ✓ |
| `dir` | direction | ✓ | ✓ | ✓ | ✓ |
| `duration` | Durée | ✓ | ✓ | ✓ | ✓ |
| `expand` | Agrandir | ✓ | – | ✓ | – |
| `here` | Position actuelle | ✓ | ✓ | ✓ | ✓ |
| `home` | Maison | ✓ | ✓ | ✓ | ✓ |
| `homeAddr` | Adresse de la maison | ✓ | ✓ | ✓ | ✓ |
| `homePlaceholder` | ex. 12 rue de l’Exemple, 94300 Vincennes | ✓ | ✓ | ✓ | ✓ |
| `inMin` | dans {n} min | ✓ | ✓ | ✓ | ✓ |
| `language` | Langue | ✓ | ✓ | ✓ | ✓ |
| `lastBoard` | Dernier {l} | ✓ | ✓ | ✓ | ✓ |
| `lastRide` | Dernier trajet | ✓ | ✓ | ✓ | ✓ |
| `lateBy` | Départ conseillé dépassé de | ✓ | ✓ | ✓ | ✓ |
| `leaveBy` | Pars avant | ✓ | ✓ | ✓ | ✓ |
| `leaveIn` | Départ dans | ✓ | ✓ | ✓ | ✓ |
| `locNote` | Localisation non connectée : aucune auto | ✓ | ✓ | ✓ | ✓ |
| `manual` | Station de départ (saisie manuelle) | ✓ | ✓ | ✓ | ✓ |
| `manualHint` | Le trajet DEMO reste fixe : cette saisie | ✓ | ✓ | ✓ | ✓ |
| `manualPlaceholder` | ex. Place d’Italie | ✓ | ✓ | ✓ | ✓ |
| `margin` | marge de 5 min incluse | ✓ | ✓ | ✓ | ✓ |
| `menuDemo` | Démo | ✓ | – | – | – |
| `menuLanguage` | Basculer FR / EN | ✓ | – | – | – |
| `menuPause` | Mettre l’horloge DEMO en pause | ✓ | ✓ | ✓ | ✓ |
| `menuRestart` | Revenir à l’heure du scénario | ✓ | ✓ | ✓ | ✓ |
| `menuResume` | Relancer l’horloge DEMO | ✓ | ✓ | ✓ | ✓ |
| `menuScenario` | Scénario DEMO | ✓ | – | – | – |
| `min` | min | ✓ | ✓ | ✓ | ✓ |
| `missedLbl` | Dernier trajet passé | ✓ | ✓ | ✓ | ✓ |
| `nextDay` | Les heures marquées +1 sont après minuit | ✓ | ✓ | ✓ | ✓ |
| `nextDayShort` | le lendemain | – | – | – | – |
| `nextTitle` | Prochain passage | ✓ | ✓ | ✓ | ✓ |
| `noData` | Données indisponibles | ✓ | ✓ | ✓ | ✓ |
| `now` | Heure actuelle | ✓ | ✓ | ✓ | ✓ |
| `openSettings` | Ouvrir les réglages | ✓ | ✓ | – | – |
| `plusOne` | +1 = le lendemain (après minuit). | ✓ | ✓ | ✓ | ✓ |
| `prim` | API PRIM : non connectée | ✓ | ✓ | ✓ | ✓ |
| `r_apiError` | Erreur de la source de données : aucune  | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `r_locationDenied` | Position refusée : choisis une station d | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `r_noData` | Données manquantes : aucune heure n’est  | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `r_noRoute` | Aucun trajet trouvé vers la maison : auc | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `r_notLast` | Le trajet est parti, mais ce n’était pas | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `r_transferInvalid` | Correspondance impossible dans les donné | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `routeMissed` | Ce trajet n’est plus possible ce soir (D | ✓ | ✓ | ✓ | ✓ |
| `routeStart` | Départ du trajet | ✓ | ✓ | ✓ | ✓ |
| `routeUnknown` | Impossible d’afficher le trajet : donnée | ✓ | ✓ | ✓ | ✓ |
| `sHome` | Accueil | ✓ | ✓ | ✓ | ✓ |
| `sRoute` | Trajet | ✓ | ✓ | ✓ | ✓ |
| `sSettings` | Réglages | ✓ | ✓ | ✓ | ✓ |
| `save` | Enregistrer | ✓ | ✓ | ✓ | ✓ |
| `saved` | Enregistré sur cet appareil. | ✓ | ✓ | ✓ | ✓ |
| `sc_DEADLINE_PASSED` | DEADLINE_PASSED · 00:09 | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_IDLE` | IDLE · 23:30 (beaucoup de temps) | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_MISSED` | MISSED · 00:17 | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_READY` | READY · 23:49 (se préparer) | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_RUN` | RUN · 00:01 (partir) | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_UNKNOWN` | UNKNOWN · aucune donnée | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_after-midnight` | Après minuit (00:20) | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_api-error` | Erreur de la source | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_dst-autumn` | Changement d’heure, automne | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_dst-spring` | Changement d’heure, printemps | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_no-route` | Aucun trajet | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_permission-denied` | Position refusée | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_stale-data` | Données anciennes | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `sc_transfer-fail` | Correspondance impossible | ✓(접두사) | ✓(접두사) | ✓(접두사) | ✓(접두사) |
| `search` | Rechercher | – | – | – | – |
| `searchHow` | La recherche d’adresse n’est pas encore  | ✓ | ✓ | ✓ | ✓ |
| `searchOff` | Recherche d’adresse non connectée (DEMO) | – | – | – | – |
| `searchUnavailable` | Recherche indisponible | ✓ | ✓ | ✓ | ✓ |
| `seeRoute` | Voir le trajet | ✓ | ✓ | ✓ | ✓ |
| `serviceEnded` | Service terminé (DEMO) | ✓ | ✓ | ✓ | ✓ |
| `setTitle` | Réglages | ✓ | ✓ | ✓ | ✓ |
| `simPos` | Position du train simulée · DEMO | ✓ | ✓ | ✓ | ✓ |
| `stale` | Données anciennes : mises à jour il y a  | ✓ | ✓ | ✓ | ✓ |
| `stop1` | arrêt | ✓ | ✓ | ✓ | ✓ |
| `stops` | arrêts | ✓ | ✓ | ✓ | ✓ |
| `summary` | Résumé | – | – | ✓ | ✓ |
| `then` | Ensuite | ✓ | ✓ | ✓ | ✓ |
| `transfer` | Correspondance | ✓ | ✓ | ✓ | ✓ |
| `transfers0` | Direct | ✓ | ✓ | ✓ | ✓ |
| `transfers1` | 1 correspondance | ✓ | ✓ | ✓ | ✓ |
| `transfersN` | {n} correspondances | ✓ | ✓ | ✓ | ✓ |
| `unknownLbl` | Horaires indisponibles | ✓ | ✓ | ✓ | ✓ |
| `unsaved` | Modifications non enregistrées. | ✓ | ✓ | ✓ | ✓ |
| `updatedAt` | Données du {t} | – | – | – | – |
| `useLoc` | Utiliser ma position | ✓ | ✓ | ✓ | ✓ |
| `wait` | attente | ✓ | ✓ | ✓ | ✓ |
| `walk` | Marche | ✓ | ✓ | ✓ | ✓ |
| `walkTo` | Marche {n} min jusqu’à la station | ✓ | ✓ | ✓ | ✓ |
| `walking` | Marche | ✓ | ✓ | ✓ | ✓ |
