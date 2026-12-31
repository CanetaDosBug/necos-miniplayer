from .teletext import PLAYER as original
from copy import deepcopy
PLAYER = ("keyspt", deepcopy(original[1]))
for el in PLAYER[1]["elements"]:
 if el["type"]=="text":
  s=el["props"]["text"]
  el["props"]["text"]={'Previous': 'Voltar', 'Play': 'Tocar', 'Pause': 'Pausa', 'Next': 'Próx.', 'Like': 'Curtir'}.get(s,s)
