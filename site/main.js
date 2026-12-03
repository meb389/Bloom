// The app's App Store link. If set to null, the download buttons read "Coming soon to the App Store".
const APP_STORE_URL = "https://apps.apple.com/app/id6840982522";

document.documentElement.classList.add("js");

document.querySelectorAll("[data-app-store]").forEach((link) => {
  if (APP_STORE_URL) {
    link.href = APP_STORE_URL;
  } else {
    link.removeAttribute("href");
    link.setAttribute("aria-disabled", "true");
    link.style.cursor = "default";
    const small = link.querySelector("small");
    if (small) small.textContent = "Coming soon to the";
  }
});

document.querySelectorAll("[data-year]").forEach((el) => { el.textContent = new Date().getFullYear(); });

// Fade sections up as they scroll in, and light the rating stars.
const targets = document.querySelectorAll(".reveal, .stars");
if ("IntersectionObserver" in window) {
  const io = new IntersectionObserver((entries) => {
    entries.forEach((entry) => {
      if (!entry.isIntersecting) return;
      entry.target.classList.add(entry.target.classList.contains("stars") ? "lit" : "in");
      io.unobserve(entry.target);
    });
  }, { threshold: 0.2 });
  targets.forEach((el) => io.observe(el));
} else {
  targets.forEach((el) => el.classList.add("in", "lit"));
}
