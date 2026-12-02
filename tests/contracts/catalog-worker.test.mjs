import assert from "node:assert/strict";
import test from "node:test";
import snapshot from "../../catalog/mods.json" with {type: "json"};
import worker from "../../services/catalog-worker/catalog.mjs";
import gateway from "../../services/update-worker/app-updates.mjs";

const rawDocument = JSON.stringify(snapshot, null, 2) + "\n";
const expectedKey = "catalog/revisions/" + snapshot.revision + ".json";
const signature = "ed25519-test-signature";
const env = {
  CATALOG_SIGNATURE: signature,
  PACKAGES: {
    get: async key => {
      assert.equal(key, expectedKey);
      return {body: rawDocument};
    },
    head: async key => {
      assert.equal(key, expectedKey);
      return {size: rawDocument.length};
    }
  }
};

test("catalog-worker accepts app and loaderApi query params while preserving signed R2 bytes and ETag", async () => {
  const baseUrl = "https://machineparty.ailaogong.men/v1/catalog.json?inventory=id&prepare=1";
  const clientUrl = baseUrl + "&app=0.2.9&loaderApi=2";

  const baseRes = await worker.fetch(new Request(baseUrl), env);
  const clientRes = await worker.fetch(new Request(clientUrl), env);

  assert.equal(clientRes.status, 200);
  assert.equal(clientRes.headers.get("ETag"), baseRes.headers.get("ETag"));
  assert.equal(clientRes.headers.get("ETag"), '"' + snapshot.revision + '"');
  assert.equal(clientRes.headers.get("X-Mod-Catalog-Signature"), signature);
  assert.equal(clientRes.headers.get("Access-Control-Expose-Headers"), "X-Mod-Catalog-Signature");
  assert.equal(await clientRes.text(), rawDocument);

  const notModified = await worker.fetch(new Request(clientUrl, {
    headers: {"If-None-Match": clientRes.headers.get("ETag")}
  }), env);
  assert.equal(notModified.status, 304);
  assert.equal(notModified.headers.get("X-Mod-Catalog-Signature"), signature);

  const headRes = await worker.fetch(new Request(clientUrl, {method: "HEAD"}), env);
  assert.equal(headRes.status, 200);
  assert.equal(headRes.headers.get("ETag"), '"' + snapshot.revision + '"');
  assert.equal(headRes.headers.get("X-Mod-Catalog-Signature"), signature);

  const viaGateway = await gateway.fetch(new Request(clientUrl), {
    CATALOG: {fetch: req => worker.fetch(req, env)}
  });
  assert.equal(viaGateway.status, 200);
  assert.equal(viaGateway.headers.get("X-Mod-Catalog-Signature"), signature);
  assert.equal(await viaGateway.text(), rawDocument);
});
