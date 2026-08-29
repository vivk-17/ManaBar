# ManaBar

An addon for World of Warcraft 1.12.1 on the [Emberveil](https://emberveil.org) server.

Mana in bear and cat form: the client hides it, so the addon keeps count itself.

![version](https://img.shields.io/badge/version-0.1.0-blue) ![client](https://img.shields.io/badge/client-1.12.1-orange)

[Русский](#manabar-по-русски)

## Why

In a form the client swaps the resource: `UnitMana("player")` returns rage or
energy, and there is no call anywhere in the API that hands mana back on its
own. The mana is still there and still regenerates — it is simply invisible.

## How it counts

- in caster form it reads the true numbers and **measures the regeneration
  rate for real** — how much mana arrives per second, kept separately for
  resting;
- while shifted it advances that number itself: five seconds of pause after
  the shift, then regen;
- Innervate is caught by its buff icon, one-off mana from potions by the
  combat log line, in Russian and in English;
- on leaving the form it checks the guess against the truth and **learns from
  the error**: a short visit corrects the shift cost, a long one the
  regeneration correction inside forms;
- going straight from bear to cat, without a stop in caster form, is counted
  as well.

The number is an estimate, and the bar says so with a tilde: `~78%`.

## How it looks

Two modes, switched in the settings:

- **own bar** — a separate draggable strip;
- **over the player bar** — a strip under the stock resource bar, a little
  wider than it.

The label shows percent, numbers (`609/809`), both, or nothing. Thickness is
thin, medium or thick. The colour is the game's own mana blue.

## Installation

1. Download the archive from [releases](../../releases).
2. Unpack the `ManaBar` folder into `Interface/AddOns`.
3. The path should end up like this: `Interface/AddOns/ManaBar/ManaBar.toc`

## Commands

| Command | What it does |
| --- | --- |
| `/mb` | the settings window |
| `/mb mode own\|player` | own bar, or over the player bar |
| `/mb text pct\|num\|both\|off` | what the label says |
| `/mb size N`, `/mb width N` | thickness and width |
| `/mb always` | show outside forms too |
| `/mb lock` | lock the bar in place |
| `/mb calib` | show the measurements |
| `/mb reset` | reset the settings; the measurements are kept |
| `/mb lang ru\|en\|auto` | language |

Settings and measurements are stored **per character**: the spirit and gear of
one druid never get mixed up with another's.

## What it cannot do

While you are in a form the addon cannot see a change of gear or an intellect
buff — the maximum will catch up the first time you leave. After a long fight
with potions a couple of percent of drift is possible.

Interface languages: Russian and English, picked from the client locale.

---

# ManaBar по-русски

Аддон для World of Warcraft 1.12.1 (сервер [Emberveil](https://emberveil.org)).

Мана в облике медведя и кошки: клиент её прячет, поэтому аддон считает её сам.

## Зачем

В облике клиент подменяет ресурс: `UnitMana("player")` возвращает ярость или
энергию, и ни одной функции, которая отдала бы ману отдельно, в API нет. Мана
при этом никуда не девается и продолжает восстанавливаться — её просто не видно.

## Как считает

- в обычной форме читает настоящие значения и **замеряет реген по факту** —
  сколько маны прибавляется за секунду, отдельно для отдыха;
- в облике ведёт счёт сам: пауза пять секунд после перевоплощения, потом реген;
- Возрождение ловит по иконке баффа, разовую ману из зелий — по строке
  боевого лога, на русском и английском;
- при выходе из облика сверяет догадку с настоящим значением и **учится на
  ошибке**: короткий заход правит стоимость перевоплощения, долгий — поправку
  к регену в облике;
- прыжок медведь → кошка мимо обычной формы тоже учитывается.

Число расчётное, и бар честно пишет об этом тильдой: `~78%`.

## Как выглядит

Два режима, переключаются в настройках:

- **свой бар** — отдельная перетаскиваемая полоска;
- **поверх бара персонажа** — полоска под штатным баром ресурса, чуть шире его.

Надпись — проценты, числа (`609/809`), то и другое, либо ничего. Толщина —
тонкая, средняя, толстая. Цвет берётся родной, из самой игры.

## Установка

1. Скачайте архив из [релизов](../../releases).
2. Распакуйте папку `ManaBar` в `Interface/AddOns`.
3. Путь должен получиться такой: `Interface/AddOns/ManaBar/ManaBar.toc`

## Команды

| Команда | Что делает |
| --- | --- |
| `/mb` | окно настроек |
| `/mb mode own\|player` | свой бар или поверх бара персонажа |
| `/mb text pct\|num\|both\|off` | что писать на баре |
| `/mb size N`, `/mb width N` | толщина и ширина |
| `/mb always` | показывать и вне облика |
| `/mb lock` | закрепить бар |
| `/mb calib` | показать замеры |
| `/mb reset` | сбросить настройки, замеры остаются |
| `/mb lang ru\|en\|auto` | язык |

Настройки и замеры хранятся **на персонажа**: дух и снаряжение одного друида
не путаются с другим.

## Чего не умеет

Пока вы в облике, аддон не видит смены снаряжения и бафов на интеллект —
максимум маны обновится при первом выходе. После долгого боя с зельями
возможно расхождение в пару процентов.

Языки интерфейса: русский и английский, определяется по языку клиента.

## Лицензия / Licence

MIT — see [LICENSE](LICENSE).
