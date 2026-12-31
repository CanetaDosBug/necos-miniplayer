from .clock import PLAYER as original
from copy import deepcopy
PLAYER = ("tenam", deepcopy(original[1]))
for el in PLAYER[1]["elements"]:
 if el["type"]=="text":
  s=el["props"]["text"]
  el["props"]["text"]={'{hour}': '10', '{ampm}': 'AM'}.get(s,s)
