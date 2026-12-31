from .clock import PLAYER as original
from copy import deepcopy
PLAYER = ("noonpm", deepcopy(original[1]))
for el in PLAYER[1]["elements"]:
 if el["type"]=="text":
  s=el["props"]["text"]
  el["props"]["text"]={'{hour}': '12', '{ampm}': 'PM'}.get(s,s)
