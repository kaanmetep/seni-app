// Seni push notifications (APNs, token auth).
// Called by database triggers (pg_net) with { type: "nudge", id }, { type: "status", user_id, state, source }
// or { type: "lead", corner_id, tracker_id, user_id, mine, theirs }.
// Secrets (Supabase → Edge Functions → Secrets): APNS_KEY (contents of the .p8), APNS_KEY_ID,
// APNS_TEAM_ID, HOOK_SECRET. Without the APNs key it logs and returns 200, so nothing breaks.
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const TOPIC = "app.getseni.ios";
const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

type Target = { token: string; sandbox: boolean };

Deno.serve(async (req) => {
  if (req.headers.get("x-seni-hook") !== Deno.env.get("HOOK_SECRET")) {
    return new Response("forbidden", { status: 403 });
  }
  const body = await req.json();
  try {
    if (body.type === "nudge") await onNudge(body.id);
    if (body.type === "status") await onStatus(body.user_id, body.state, body.source);
    if (body.type === "lead") await onLead(body.corner_id, body.tracker_id, body.user_id, body.mine, body.theirs);
  } catch (e) {
    console.error("notify failed", e);
  }
  return new Response("ok");
});

async function onNudge(id: number) {
  const { data: n } = await supabase.from("nudges").select("corner_id, from_user, kind").eq("id", id).single();
  if (!n) return;
  const { data: members } = await supabase.from("corner_members").select("user_id, display_name").eq("corner_id", n.corner_id);
  const sender = members?.find((m) => m.user_id === n.from_user)?.display_name ?? "seni";
  const others = (members ?? []).filter((m) => m.user_id !== n.from_user).map((m) => m.user_id);
  const text = n.kind === "miss" ? "seni özledi"
    : n.kind === "poke" ? "seni dürttü"
    : n.kind === "beat" ? "sana kalp atışını gönderdi. Hissetmek için dokun."
    : "herkesi çağırıyor";
  await sendTo(others, {
    aps: { alert: { title: sender, body: text }, sound: "default", "thread-id": "nudges" },
    kind: "nudge",
  });
}

async function onStatus(userId: string, state: string, source: string) {
  const { data: mine } = await supabase.from("corner_members").select("corner_id, display_name").eq("user_id", userId);
  if (!mine?.length) return;
  const cornerIds = mine.map((m) => m.corner_id);
  const { data: members } = await supabase.from("corner_members").select("user_id").in("corner_id", cornerIds);
  const others = [...new Set((members ?? []).map((m) => m.user_id).filter((u) => u !== userId))];
  const name = mine[0].display_name;
  if (state === "home" && source === "auto") {
    // the sweet one: "Ece eve vardı"
    await sendTo(others, { aps: { alert: { title: name, body: "eve vardı" }, sound: "default", "thread-id": "status" }, kind: "status" });
  } else {
    // everything else: silent, so widgets refresh
    await sendTo(others, { aps: { "content-available": 1 }, kind: "status" }, true);
  }
}

// "Arda Tuvalet liginde öne geçti. 5 · 3"
async function onLead(cornerId: string, trackerId: string, userId: string, mine: number, theirs: number) {
  const { data: t } = await supabase.from("trackers").select("title").eq("corner_id", cornerId).eq("id", trackerId).single();
  const { data: members } = await supabase.from("corner_members").select("user_id, display_name").eq("corner_id", cornerId);
  const name = members?.find((m) => m.user_id === userId)?.display_name ?? "seni";
  const others = (members ?? []).filter((m) => m.user_id !== userId).map((m) => m.user_id);
  const where = trackerId === "poop" ? "Tuvalet liginde" : `“${t?.title ?? "Sayaç"}” sayacında`;
  await sendTo(others, {
    aps: { alert: { body: `${name} ${where} öne geçti. ${mine} · ${theirs}` }, sound: "default", "thread-id": "trackers" },
    kind: "lead",
  });
}

async function sendTo(userIds: string[], payload: Record<string, unknown>, background = false) {
  if (!userIds.length) return;
  const { data: profiles } = await supabase.from("profiles").select("apns_token, apns_sandbox").in("id", userIds);
  const targets: Target[] = (profiles ?? []).filter((p) => p.apns_token).map((p) => ({ token: p.apns_token, sandbox: p.apns_sandbox }));
  const jwt = await apnsJWT();
  if (!jwt) {
    console.log("APNs not configured; would send", payload, "to", targets.length, "devices");
    return;
  }
  await Promise.all(targets.map(async (t) => {
    const host = t.sandbox ? "api.sandbox.push.apple.com" : "api.push.apple.com";
    const res = await fetch(`https://${host}/3/device/${t.token}`, {
      method: "POST",
      headers: {
        authorization: `bearer ${jwt}`,
        "apns-topic": TOPIC,
        "apns-push-type": background ? "background" : "alert",
        "apns-priority": background ? "5" : "10",
      },
      body: JSON.stringify(payload),
    });
    if (res.status === 410 || res.status === 400) {
      // token no longer valid: forget it
      await supabase.from("profiles").update({ apns_token: null }).eq("apns_token", t.token);
    }
  }));
}

let cached: { jwt: string; at: number } | null = null;

async function apnsJWT(): Promise<string | null> {
  const p8 = Deno.env.get("APNS_KEY"), keyId = Deno.env.get("APNS_KEY_ID"), team = Deno.env.get("APNS_TEAM_ID");
  if (!p8 || !keyId || !team) return null;
  if (cached && Date.now() - cached.at < 40 * 60 * 1000) return cached.jwt;
  const pem = p8.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const enc = (o: unknown) => b64url(new TextEncoder().encode(JSON.stringify(o)));
  const unsigned = `${enc({ alg: "ES256", kid: keyId })}.${enc({ iss: team, iat: Math.floor(Date.now() / 1000) })}`;
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(unsigned)));
  cached = { jwt: `${unsigned}.${b64url(sig)}`, at: Date.now() };
  return cached.jwt;
}

function b64url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
