#!/bin/bash
# mkp.sh NAME rc|wy|du DODGE POTWAIT [P3 P4 RED]
N=$1; K=$2
sed "s#{DIR}#/tmp/ai/$N#g; s#{DODGE}#$3#g; s#{POTWAIT}#$4#g" /tmp/ai/head.md > /tmp/ai/$N/prompt.md
sed "s#{P3}#${5:-75%}#; s#{P4}#${6:-50%}#; s#{RED}#${7:-, where everything he does hurts half as much again}#" /tmp/ai/${K}_body.md >> /tmp/ai/$N/prompt.md
