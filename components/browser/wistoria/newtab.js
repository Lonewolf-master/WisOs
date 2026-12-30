// An address opens directly. Anything else goes to the search engine that the
// user chose in the browser's settings.
const state = document.querySelector("#state");
const network = () => { state.textContent = navigator.onLine ? "" : "You are not connected to the internet. Files on this PC still open."; };
addEventListener("online", network);
addEventListener("offline", network);
network();

document.querySelector("form").addEventListener("submit", (event) => {
  event.preventDefault();
  const words = event.target.words.value.trim();
  if (!words) return;
  if (/^https?:\/\/\S+$/i.test(words)) location.href = words;
  else if (/^localhost(:\d+)?(\/\S*)?$/i.test(words)) location.href = "http://" + words;
  else if (/^[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}(:\d+)?([/?#]\S*)?$/i.test(words)) location.href = "https://" + words;
  else chrome.search.query({ text: words, disposition: "CURRENT_TAB" });
});
