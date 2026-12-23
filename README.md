# ovh-vps-alert

Get a Telegram alert when an OVHcloud VPS is **back in stock** (or runs out again) in a European datacenter.

The cheapest OVH VPS plans are often out of stock and come back without notice. This small script watches the stock for you, for free, on GitHub Actions: no server, no OVH account, just a Telegram bot.

```
🟢 vps-2027-model2 AVAILABLE
Datacenter: GRA (eu-west-gra)
Linux: out-of-stock → available
Order on OVHcloud
```

## How it works

- Every 5 minutes, the workflow queries the public OVH API (no authentication):
  `GET https://eu.api.ovh.com/v1/vps/order/rule/datacenter?ovhSubsidiary=FR&planCode=<plan>`
- It keeps only European datacenters (`eu-*`: Gravelines, Strasbourg, Roubaix, Limburg, Erith, Warsaw, Milan) and Linux stock.
- It compares with the last known state (`state.json`, committed back automatically) and alerts **only on a change**: `out-of-stock → available` or the reverse. No spam.
- If the OVH API or Telegram fails, nothing is lost: the state is not updated and the next run retries.

## Setup (5 minutes)

1. **Fork** this repo, then in your fork: **Actions** tab → enable workflows.
2. **Create a Telegram bot**: message [@BotFather](https://t.me/BotFather), send `/newbot`, keep the token. Then send a message to your bot and open `https://api.telegram.org/bot<TOKEN>/getUpdates` to read your `chat.id`.
3. **Add the two secrets** (Settings → Secrets and variables → Actions), or from the command line:
   ```bash
   gh secret set TG_TOKEN -R <you>/ovh-vps-alert
   gh secret set TG_CHAT  -R <you>/ovh-vps-alert
   ```
4. **Pick the VPS plans** to watch in `plans.txt` (uncomment the lines). The `planCode` is in the [OVHcloud configurator](https://www.ovhcloud.com/fr/vps/) URL: `...?planCode=vps-2027-model1`.
5. **Test**: Actions → “OVH VPS stock” → Run workflow, tick “Send a Telegram test message”.
6. **Turn monitoring on**: in `.github/workflows/check.yml`, uncomment the two `schedule` / `cron` lines.

On the first run, each plan's state is recorded without an alert; notifications start at the next change.

## Options

| Variable | Purpose | Default |
|---|---|---|
| `OVH_SUBSIDIARY` | OVH subsidiary to query (`FR`, `DE`, `GB`…) | `FR` |
| `DRY_RUN` | `1` = print messages instead of sending them | `0` |

Local test (dependencies: `bash`, `curl`, `jq`):

```bash
DRY_RUN=1 ./check.sh
```

## Good to know

- GitHub Actions cron is “best effort”: a run may be delayed by a few minutes at busy times.
- GitHub pauses scheduled workflows in a public repo after 60 days without commits. The `state.json` commit on each stock change is usually enough; otherwise, re-enable the workflow from the Actions tab.
- Once your VPS is ordered, comment the `schedule` lines out again to stop monitoring.

## License

[MIT](LICENSE)
