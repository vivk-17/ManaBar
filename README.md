# ManaBar

Аддон для World of Warcraft 1.12.1 (сервер [Emberveil](https://emberveil.org)).

Мана в облике медведя и кошки: клиент её прячет, поэтому аддон считает её сам.

![версия](https://img.shields.io/badge/version-0.1.0-blue) ![клиент](https://img.shields.io/badge/client-1.12.1-orange)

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

---

# ManaBar (English)

An addon for World of Warcraft 1.12.1 on the [Emberveil](https://emberveil.org)
server: mana while shapeshifted, which the client refuses to show.

In bear and cat form the client swaps the player's resource, and no API call
hands mana back on its own. The mana is still there and still regenerates --
it is simply invisible.

So the addon keeps count. It reads the true numbers whenever mana is the
active resource and measures the real regeneration rate on this server rather
than trusting a formula. While shifted it advances that number itself, catches
Innervate by its buff icon and potions from the combat log, and every time the
player leaves the form it compares the guess against the truth and learns from
the difference: what a shift costs, and how fast mana comes back inside a form.

The number is an estimate, and the bar says so with a `~`.

Two display modes -- an own draggable bar, or a strip under the stock player
resource bar. The label can show percent, numbers, both or nothing. Русский and
English, picked from the client locale.

## Installation

Unpack the `ManaBar` folder into `Interface/AddOns` so that
`Interface/AddOns/ManaBar/ManaBar.toc` exists.

## Licence

MIT — see [LICENSE](LICENSE).
