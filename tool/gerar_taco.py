"""Gera assets/taco.json a partir da Tabela TACO (4ª edição, NEPA/Unicamp).

Fonte dos CSVs: https://github.com/raulfdm/taco-api (licença MIT), pasta references/csv.
Uso: python3 tool/gerar_taco.py food.csv nutrients.csv categories.csv > assets/taco.json
Cada linha: [id, nome, categoria, kcal, proteína g, carboidrato g, gordura g, fibra g] por 100 g.
Alimentos sem valor de energia na TACO ficam de fora; "traço" ou vazio vira 0.
"""
import csv
import json
import sys


def num(v):
    try:
        return round(float(v), 1)
    except (TypeError, ValueError):
        return 0


def main(food, nutrients, category):
    cats = {r['id']: r['name'] for r in csv.DictReader(open(category, encoding='utf-8'))}
    nut = {r['foodId']: r for r in csv.DictReader(open(nutrients, encoding='utf-8'))}
    out = []
    for r in csv.DictReader(open(food, encoding='utf-8')):
        n = nut.get(r['id'])
        if not n or n['kcal'].strip() == '':
            continue
        out.append([int(r['id']), r['name'].strip(), cats.get(r['categoryId'], ''), num(n['kcal']), num(n['protein']),
                    num(n['carbohydrates']), num(n['lipids']), num(n['dietaryFiber'])])
    json.dump(out, sys.stdout, ensure_ascii=False, separators=(',', ':'))


if __name__ == '__main__':
    main(*sys.argv[1:4])
