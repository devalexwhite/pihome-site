const copy = document.querySelector("#copy");
const label = copy.querySelector("span");
let reset;
copy.onclick = async () => {
  const command = document.querySelector(".command code");
  try {
    await navigator.clipboard.writeText(command.textContent);
    label.textContent = "Copied";
  } catch {
    window.getSelection().selectAllChildren(command);
    label.textContent = "Select";
  }
  clearTimeout(reset);
  reset = setTimeout(() => (label.textContent = "Copy"), 2000);
};

const scenes = Array.from(document.querySelectorAll("[data-scene]"));
const play = document.querySelector("#play");
const display = document.querySelector("#screen");
let playing = !matchMedia("(prefers-reduced-motion: reduce)").matches;
let current = 0;
let advance;
function show(index) {
  clearTimeout(advance);
  current = index;
  scenes.forEach((button, i) => button.setAttribute("aria-pressed", i === index));
  const button = scenes[index];
  display.src = button.dataset.scene + (playing ? ".gif" : ".png");
  display.alt = "PiHome dashboard — " + button.textContent;
  play.classList.toggle("stopped", !playing);
  play.setAttribute("aria-label", playing ? "Pause preview" : "Play preview");
  if (playing) advance = setTimeout(() => show((index + 1) % scenes.length), 6000);
}
scenes.forEach((button, i) => (button.onclick = () => show(i)));
play.onclick = () => {
  playing = !playing;
  show(current);
};
show(0);
