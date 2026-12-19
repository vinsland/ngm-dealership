"use strict";

(() => {
  if (location.hostname !== "127.0.0.1") return;
  const form = document.querySelector("#at-home-form");
  const inventory = JSON.parse(document.querySelector("#review-inventory").textContent);
  const byId = id => document.getElementById(id);
  const fields = form.elements;
  const address = byId("address-step");
  const check = byId("check-address");
  const send = byId("send-request");
  const status = byId("request-status");
  const label = zone => zone === "standard" ? "$" + verified.fee + " standard fee" : "Custom quote required";
  let verified = null, revision = 0, sending = false, uncertain = false;
  const date = new Intl.DateTimeFormat("en-CA", { timeZone: "America/Los_Angeles", year: "numeric", month: "2-digit", day: "2-digit" });
  const parts = Object.fromEntries(date.formatToParts().map(({type, value}) => [type, value]));
  fields.date.min = fields.alternative.min = [parts.year, parts.month, parts.day].join("-");

  const selected = () => inventory.find(v => v.id === fields.vehicle.value);
  const data = () => Object.fromEntries(new FormData(form));
  function step(id, visible) {
    const el = byId(id);
    el.hidden = el.disabled = !visible;
  }
  function updatePricing(zone = "") {
    const price = byId("service-price"), area = byId("service-area");
    price.textContent = { standard: verified?.fee ? "$" + verified.fee : price.dataset.standard, extended: "Custom quote", outside: "Unavailable", manual: "Manual review" }[zone] || price.dataset.standard;
    area.textContent = { extended: "Extended service · Pricing confirmed by NGM", outside: "Outside the current service area", manual: "Eligibility and pricing not confirmed" }[zone] || area.dataset.standard;
    byId("purchase-credit").hidden = ["outside", "manual"].includes(zone);
  }
  function updateSubmit() {
    send.disabled = sending || uncertain || !verified || !form.checkValidity();
  }
  function summary() {
    if (!verified || !selected()) { byId("summary").textContent = ""; return; }
    const location = [fields.street.value, fields.unit.value, fields.city.value, fields.state.value, fields.zip.value].filter(Boolean).join(", ");
    byId("summary").textContent = [selected().name, location, verified.zone === "manual" ? "Manual address review; no price confirmed" : label(verified.zone), fields.date.value, fields.window.value].filter(Boolean).join(" · ");
  }
  function choose(id) {
    fields.vehicle.value = inventory.some(v => v.id === id) ? id : "";
    const v = selected(), panel = byId("selected-vehicle");
    panel.replaceChildren();
    if (v) {
      const img = document.createElement("img");
      img.src = v.image;
      img.alt = v.alt;
      const title = document.createElement("strong"), facts = document.createElement("p"), price = document.createElement("span");
      title.textContent = v.name;
      facts.className = "ah-vehicle-facts";
      price.textContent = "$" + v.price.toLocaleString("en-US");
      facts.append(v.mileage.toLocaleString("en-US") + " miles", price);
      panel.append(img, title, facts);
    }
    byId("complimentary").href = v ? "/?lead_vehicle=" + encodeURIComponent(v.id) + "&lead_intent=test_drive#contact" : "/#contact";
    summary();
  }
  function resetCheck(message = "") {
    revision++;
    verified = null;
    fields.terms.checked = false;
    step("appointment-step", true);
    byId("terms-copy").textContent = "I understand this is a request, not a confirmed appointment.";
    send.textContent = "Request Test Drive";
    updatePricing();
    summary();
    updateSubmit();
    byId("alternatives").hidden = true;
    byId("availability").textContent = message;
  }
  async function post(action, body) {
    const response = await fetch("/review-api/" + action, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body), signal: AbortSignal.timeout(8000) });
    const result = await response.json();
    if (!response.ok) throw new Error(result.error || "Review request failed.");
    return result;
  }

  form.hidden = false;
  const requested = new URLSearchParams(location.search).get("vehicle");
  choose(requested === null ? inventory[0]?.id : requested);
  resetCheck();
  form.addEventListener("input", e => {
    if (address.contains(e.target) || e.target === fields.scenario) resetCheck("Location or simulated route changed. Check availability again.");
    if (e.target === fields.vehicle) choose(fields.vehicle.value);
    summary();
    updateSubmit();
  });
  document.querySelectorAll("[data-select-vehicle]").forEach(link => link.addEventListener("click", e => {
    if (e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
    e.preventDefault();
    choose(link.dataset.selectVehicle);
    fields.vehicle.focus();
    updateSubmit();
    byId("request").scrollIntoView();
  }));
  check.addEventListener("click", async () => {
    if (uncertain) return;
    if (!fields.vehicle.reportValidity() || ![...address.querySelectorAll("input[required]")].every(el => el.reportValidity())) return;
    resetCheck("Checking simulated route...");
    const current = revision;
    check.disabled = true;
    try {
      const r = await post("check", data());
      if (current !== revision) return;
      if (r.zone === "outside") {
        updatePricing("outside");
        byId("availability").textContent = "Simulated: Your address is outside our current service area. Request a complimentary test drive at our dealership.";
        byId("alternatives").hidden = false;
        return;
      }
      if (r.zone === "invalid" || r.zone === "ambiguous") {
        byId("availability").textContent = r.zone === "invalid" ? "Simulated: Invalid address. Check the details." : "Simulated: Address needs clarification. Check the street and unit.";
        return;
      }
      verified = r;
      const manual = r.zone === "manual";
      byId("availability").textContent = manual ? "Simulated: We couldn't verify your address automatically. Our team can review your location manually." : "Simulated: " + label(r.zone) + ". " + (r.zone === "standard" ? "Fully credited toward an eligible vehicle purchase." : "NGM will confirm availability and pricing.");
      step("appointment-step", !manual);
      updatePricing(r.zone);
      send.textContent = manual ? "Request Manual Address Review" : r.zone === "extended" ? "Request a Custom Quote" : "Request Test Drive";
      byId("terms-copy").textContent = manual ? "I understand this is a manual address review and no service eligibility or price is confirmed." :
        r.zone === "extended" ? "I understand this is a quote inquiry, not a confirmed booking, and pricing requires manual confirmation." :
        "I understand this is a request, not a confirmed booking. The " + label(r.zone) + " is credited toward an eligible vehicle purchase and retained if I do not buy after a completed visit.";
      summary();
      updateSubmit();
    } catch (error) {
      if (current === revision) byId("availability").textContent = error.message;
    } finally { check.disabled = false; }
  });

  form.addEventListener("submit", async e => {
    e.preventDefault();
    if (!verified || !selected() || sending || uncertain || !form.reportValidity()) return;
    const v = selected(), body = { ...data(), token: verified.token };
    sending = true; send.disabled = check.disabled = true;
    const enabled = [...form.elements].filter(el => el.tagName !== "FIELDSET" && !el.disabled);
    enabled.forEach(el => { el.disabled = true; });
    status.textContent = "Processing simulated request...";
    let result;
    try {
      if (body.submission === "timeout") throw new DOMException("Timeout", "TimeoutError");
      result = await post("submit", body);
      if (result.accepted !== true || result.simulated !== true) throw new Error("No acceptance confirmation.");
      form.reset(); choose(""); resetCheck();
      status.textContent = "Simulated acceptance: Thank you for your request. No inquiry was sent and no appointment is confirmed.";
    } catch (error) {
      uncertain = error.name === "TimeoutError" || error instanceof TypeError;
      status.textContent = uncertain ? "We couldn't confirm the outcome. Do not retry this request automatically." : error.message;
      return;
    } finally {
      sending = false; check.disabled = uncertain;
      enabled.forEach(el => { el.disabled = false; });
      updateSubmit();
    }
    if (["standard", "extended"].includes(result.zone)) {
      try {
        window.dataLayer = window.dataLayer || [];
        window.dataLayer.push({ item_id: null, vehicle_year: null, vehicle_make: null, vehicle_model: null, vehicle_trim: null, test_drive_type: null, service_zone: null });
        window.dataLayer.push({ event: "generate_lead", lead_type: "test_drive", test_drive_type: "at_home", service_zone: result.zone,
          item_id: v.id, vehicle_year: v.year, vehicle_make: v.make, vehicle_model: v.model, vehicle_trim: v.trim });
      } catch {}
    }
  });
})();
