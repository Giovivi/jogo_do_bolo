class_name GameRules
extends Resource
## Regras gerais do protótipo (troca, reanimação, feedback).

@export_group("Câmera")
## Giro em torno do eixo vertical (45 = isométrica clássica, 0 = de frente).
@export var camera_yaw_degrees: float = 0.0
## Inclinação para baixo (mais perto de 0 = câmera mais baixa).
@export var camera_pitch_degrees: float = 22.0
## Falso = ortográfica; verdadeiro = perspectiva (dá mais profundidade).
@export var camera_perspective: bool = true
@export var camera_fov: float = 35.0
## Altura (em metros) do quadro visível.
@export var camera_view_height: float = 15.0
## Altura do herói na tela, contada de baixo (0,5 = centro).
@export_range(0.1, 0.5) var camera_hero_screen_fraction: float = 0.30
## "Câmera segue a mira": até quantos metros o foco anda na direção do
## cursor (0 desliga). O menu de configurações muda este valor.
@export_range(0.0, 3.0) var camera_aim_follow: float = 1.5
## Distância da câmera por nível de zona (aberto é 100%).
@export var camera_zoom_medium: float = 0.8
@export var camera_zoom_closed: float = 0.65
## Transição de zoom entre salas, em segundos.
@export var camera_zone_transition: float = 0.8
## Quanto o herói precisa entrar na outra sala para o zoom mudar (m).
@export var camera_zone_hysteresis: float = 1.0
## Paredes na frente do herói ficam transparentes. Desligado: a decisão
## da seção 3.7 é que nada fica transparente (o corte baixo continua).
@export var wall_fade: bool = false

@export_group("Câmera atrás do herói (teste)")
## Verdadeiro = câmera baixa atrás do herói, girada pelo mouse (estilo GTA);
## falso = a câmera de cima. A tela de Opções troca este valor.
@export var camera_behind: bool = true
## Distância da câmera até o ponto que ela olha, acima do herói (m).
@export var behind_distance: float = 4.6
## Roda do mouse: distância mínima e máxima da câmera (m), quanto cada
## clique muda e quanto tempo (s) a câmera leva para deslizar até lá.
@export var zoom_min_distance: float = 2.0
@export var zoom_max_distance: float = 8.0
@export var zoom_step: float = 0.5
@export var zoom_smooth_time: float = 0.25
## Altura do ponto que a câmera olha, acima dos pés (m).
@export var behind_pivot_height: float = 1.5
## Inclinação para baixo na posição padrão (graus).
@export var behind_pitch_degrees: float = 16.0
@export var behind_fov: float = 62.0
## Câmera um pouco à direita do herói (por cima do ombro), em metros.
@export var behind_shoulder: float = 0.55
## Graus de giro por pixel do mouse.
@export var behind_mouse_sensitivity: float = 0.18
## Andando sem mexer o mouse por este tempo (s), a câmera volta para trás do herói.
@export var behind_return_delay: float = 2.0
## Rapidez dessa volta (maior = mais rápido); suave, com freio no fim.
@export var behind_return_speed: float = 1.5
## Mira automática: inimigo mais perto dentro deste ângulo (graus, para
## cada lado) na frente do herói.
@export var behind_aim_cone: float = 60.0
## Retícula no centro da tela: o ataque vai para onde a câmera aponta.
## Desligada: mira automática à frente do herói. Opções troca este valor.
@export var behind_reticle: bool = false

@export_group("Cenário em corte (diorama)")
## Paredes e estrutura do lado da câmera ficam cortadas nesta altura.
@export var cutaway_height: float = 0.5
## Margem extra (m) da faixa cortada além do que a parede alta esconderia.
@export var cutaway_margin: float = 1.5
## Altura da estrutura do fundo (parede de 3 m + estrutura acima), para
## não aparecer vazio acima das paredes com a câmera baixa.
@export var backdrop_height: float = 6.0

@export_group("Troca de personagem")
@export var switch_cooldown: float = 0.2
@export var camera_slide_time: float = 0.25

@export_group("Queda e reanimação")
@export var revive_radius: float = 1.5
@export var revive_time: float = 3.0
@export var revive_health_fraction: float = 0.4

@export_group("IA dos aliados")
@export var ai_follow_min: float = 2.0
@export var ai_follow_max: float = 4.0
@export var ai_engage_radius: float = 8.0
@export var ai_leash_radius: float = 12.0
@export var ai_revive_safe_radius: float = 4.0
@export var ai_regroup_distance: float = 20.0

@export_group("Feedback")
## Desliga o tremor de câmera (opção de acessibilidade).
@export var screen_shake: bool = true
@export var hitstop_seconds: float = 0.045

@export_group("Fase")
@export var cell_unlock_time: float = 60.0
@export var fall_damage: float = 10.0
