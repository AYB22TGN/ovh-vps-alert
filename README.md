# ovh-vps-alert

Reçois une alerte Telegram quand un VPS OVHcloud **revient en stock** (ou repasse en rupture) dans un datacenter européen.

Les VPS OVH les moins chers sont souvent en rupture et reviennent sans prévenir. Ce petit script surveille le stock à ta place, gratuitement, sur GitHub Actions : pas de serveur, pas de compte OVH, juste un bot Telegram.

```
🟢 vps-2027-model2 DISPONIBLE
Datacenter : GRA (eu-west-gra)
Linux : out-of-stock → available
Commander sur OVHcloud
```

## Comment ça marche

- Toutes les 5 minutes, le workflow interroge l'API publique d'OVH (sans authentification) :
  `GET https://eu.api.ovh.com/v1/vps/order/rule/datacenter?ovhSubsidiary=FR&planCode=<plan>`
- Il ne garde que les datacenters européens (`eu-*` : Gravelines, Strasbourg, Roubaix, Limburg, Erith, Varsovie, Milan) et le stock Linux.
- Il compare avec le dernier état connu (`state.json`, recommité automatiquement) et n'alerte **que sur un changement** : `out-of-stock → available` ou l'inverse. Pas de spam.
- Si l'API OVH ou Telegram échoue, rien n'est perdu : l'état n'est pas mis à jour et il retente au passage suivant.

## Mise en route (5 minutes)

1. **Forke** ce repo, puis dans ton fork : onglet **Actions** → activer les workflows.
2. **Crée un bot Telegram** : écris à [@BotFather](https://t.me/BotFather), commande `/newbot`, garde le token. Envoie ensuite un message à ton bot, puis ouvre `https://api.telegram.org/bot<TOKEN>/getUpdates` pour lire ton `chat.id`.
3. **Ajoute les deux secrets** (Settings → Secrets and variables → Actions), ou en ligne de commande :
   ```bash
   gh secret set TG_TOKEN -R <toi>/ovh-vps-alert
   gh secret set TG_CHAT  -R <toi>/ovh-vps-alert
   ```
4. **Choisis les VPS** à surveiller dans `plans.txt` (décommente les lignes). Le `planCode` se lit dans l'URL du [configurateur OVHcloud](https://www.ovhcloud.com/fr/vps/) : `...?planCode=vps-2027-model1`.
5. **Teste** : Actions → « OVH VPS stock » → Run workflow, coche « Envoyer un message Telegram de test ».
6. **Active la surveillance** : dans `.github/workflows/check.yml`, décommente les deux lignes `schedule` / `cron`.

Au premier passage, l'état de chaque plan est enregistré sans alerte ; les notifications commencent au changement suivant.

## Options

| Variable | Rôle | Défaut |
|---|---|---|
| `OVH_SUBSIDIARY` | Filiale OVH interrogée (`FR`, `DE`, `GB`…) | `FR` |
| `DRY_RUN` | `1` = affiche les messages au lieu de les envoyer | `0` |

Test en local (dépendances : `bash`, `curl`, `jq`) :

```bash
DRY_RUN=1 ./check.sh
```

## Bon à savoir

- Le cron de GitHub Actions est « best effort » : un passage peut être retardé de quelques minutes aux heures chargées.
- GitHub met en pause les workflows planifiés d'un repo public après 60 jours sans commit. Le commit de `state.json` à chaque changement de stock suffit en général ; sinon, réactive le workflow depuis l'onglet Actions.
- Une fois ton VPS commandé, recommente les lignes `schedule` pour arrêter la surveillance.

## Licence

[MIT](LICENSE)
