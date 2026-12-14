extends Node2D

const BlindTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/BlindTrap.gd")
const ConfusionTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/ConfusionTrap.gd")
const DeathTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/DeathTrap.gd")
const FlipTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/FlipTrap.gd")
const IceTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/IceTrap.gd")
const RelightTrap = preload("res://mods-unpacked/JLannoo-DesveladoAP/traps/RelightTrap.gd")

var TrapsDict = {
    blind = BlindTrap,
    confusion = ConfusionTrap,
    death = DeathTrap,
    flip = FlipTrap,
    ice = IceTrap,
    relight = RelightTrap
}
