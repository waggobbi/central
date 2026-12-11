#!/usr/bin/env python3
"""Confere e grava no Supabase o NS lido dos e-mails "Consolidado <Operação> - dd/mm/aaaa".

Usado pela tarefa diária do Claude. Para cada e-mail, o Claude escreve um arquivo JSON
(formato abaixo) e roda:

    python3 scripts/ns_enviar.py arquivo1.json arquivo2.json ...      # confere e grava
    python3 scripts/ns_enviar.py --conferir arquivo.json             # só confere
    python3 scripts/ns_enviar.py --execucao "texto do resumo"        # registra a execução

Formato do JSON (valores copiados do e-mail exatamente como aparecem, como texto):
{
  "operacao": "araraquara",            # araraquara, nordeste-paulista, jaboticabal, centro-rondonia,
                                       # limeira, jundiai, salto-itu, oeste-saude
  "data_email": "2026-12-11",          # data do assunto
  "periodo": "01/12 a 10/12",          # do título "Relatório Consolidado (01/12 a 10/12)"
  "dados": {
    "resumo": [["Total Chamadas", "3570"], ["Nível de Serviço 20s (NS)", "73.39%"], ...],
    "tabelas": [
      {"titulo": "CONSOLIDADO", "cab": ["Métricas", "1", ..., "10", "Totais"],
       "linhas": [["Total de Chamadas", "508", ..., "3570"], ...]},
      {"titulo": "SAC", ...}, {"titulo": "CSAT · SAC", ...},
      {"titulo": "Digisac · Geral", ...}, {"titulo": "Digisac · Atendente: Gustavo", ...}
    ],
    "nps": [{"titulo": "SAC", "promotores": "365", "neutros": "181", "detratores": "421"}]
  },
  "divergencias_no_email": ["Visão Diária / Total de Chamadas"]   # opcional, ver abaixo
}

Se a conferência apontar uma soma que não bate, RELEIA o e-mail. Se o próprio e-mail
vier com a soma errada (acontece), copie como está e liste a linha em
"divergencias_no_email" como "<título da tabela> / <rótulo da linha>": essa linha deixa
de bloquear a gravação.

A gravação usa a chave pública do Hub. O "código do robô" (cabeçalho x-hub-robo) é
colocado no pedido pelas configurações do ambiente do Claude, fora deste repositório.
"""
import json
import os
import re
import sys
import urllib.error
import urllib.request

URL = "https://tqxjviarizmmdxuectqr.supabase.co/rest/v1/rpc/ns_gravar"
CHAVE_PUBLICA = "sb_publishable_Fc9DnM2mfVCgVvEne6FVfw_ua4E22Lx"
OPERACOES = {"araraquara", "nordeste-paulista", "jaboticabal", "centro-rondonia",
             "limeira", "jundiai", "salto-itu", "oeste-saude"}
# Linhas de contagem: a soma dos dias tem de bater com o total.
CONTAGENS = {"total de chamadas", "chamadas atendidas", "atendidas até 60s", "atendidas até 20s",
             "abandonadas", "abandonadas até 60s", "abandonadas após 60s",
             "1", "2", "3", "4", "5", "total respondida", "contatos"}


def numero(v):
    s = str(v).strip().replace("%", "")
    if s in ("", "-"):
        return 0.0
    if re.fullmatch(r"\d{1,3}(\.\d{3})+", s):  # 3.534 = milhar
        s = s.replace(".", "")
    return float(s.replace(",", "."))


def conferir(d):
    erros = []
    aceitas = {str(x).strip().lower() for x in d.get("divergencias_no_email") or []}
    if d.get("operacao") not in OPERACOES:
        erros.append(f"operacao inválida: {d.get('operacao')!r}")
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", str(d.get("data_email", ""))):
        erros.append("data_email deve ser AAAA-MM-DD")
    if not re.fullmatch(r"\d{2}/\d{2} a \d{2}/\d{2}", str(d.get("periodo", ""))):
        erros.append("periodo deve ser 'dd/mm a dd/mm'")
    dados = d.get("dados") or {}
    resumo = dados.get("resumo") or []
    tabelas = dados.get("tabelas") or []
    if not resumo:
        erros.append("resumo vazio")
    if not tabelas:
        erros.append("nenhuma tabela")
    for t in tabelas:
        tit, cab, linhas = t.get("titulo"), t.get("cab") or [], t.get("linhas") or []
        if not tit or len(cab) < 3 or not linhas:
            erros.append(f"tabela incompleta: {tit!r}")
            continue
        for l in linhas:
            if len(l) != len(cab):
                erros.append(f"[{tit}] linha {l[0]!r} tem {len(l)} colunas, o cabeçalho tem {len(cab)}")
                continue
            if f"{tit} / {l[0]}".strip().lower() in aceitas:
                continue
            if str(l[0]).strip().lower() in CONTAGENS and cab[-1].lower().startswith("tota"):
                try:
                    soma, total = sum(numero(x) for x in l[1:-1]), numero(l[-1])
                    if abs(soma - total) > 0.5:
                        erros.append(f"[{tit}] {l[0]}: soma dos dias {soma:g} ≠ total {total:g}")
                except ValueError:
                    erros.append(f"[{tit}] {l[0]}: valor não numérico")
        # NS 20s do total = atendidas até 20s / atendidas
        by = {str(l[0]).strip().lower(): l for l in linhas if len(l) == len(cab)}
        if all(k in by for k in ("atendidas até 20s", "chamadas atendidas", "nível de serviço 20s (%)")):
            at = numero(by["chamadas atendidas"][-1])
            if at:
                calc = numero(by["atendidas até 20s"][-1]) / at * 100
                lido = numero(by["nível de serviço 20s (%)"][-1])
                if abs(calc - lido) > 0.06:
                    erros.append(f"[{tit}] NS 20s total {lido} não bate com {calc:.2f} (até 20s ÷ atendidas)")
    # NS 20s do resumo = total da primeira tabela
    r20 = next((v for k, v in resumo if str(k).lower().startswith("nível de serviço 20s")), None)
    if r20 is not None and tabelas:
        l20 = next((l for l in tabelas[0].get("linhas", []) if str(l[0]).lower().startswith("nível de serviço 20s")), None)
        if l20 and abs(numero(r20) - numero(l20[-1])) > 0.01:
            erros.append(f"NS 20s do resumo ({r20}) ≠ total da tabela {tabelas[0]['titulo']} ({l20[-1]})")
    return erros


def enviar(corpo):
    corpo = {k: v for k, v in corpo.items() if k != "divergencias_no_email"} | (
        {"dados": corpo["dados"] | {"divergencias_no_email": corpo["divergencias_no_email"]}}
        if corpo.get("divergencias_no_email") and "dados" in corpo else {})
    req = urllib.request.Request(
        URL, data=json.dumps({"p": corpo}).encode(), method="POST",
        headers={"apikey": CHAVE_PUBLICA, "Content-Type": "application/json"})
    if os.environ.get("HUB_ROBO"):  # só para teste manual; o normal é o ambiente injetar o cabeçalho
        req.add_header("x-hub-robo", os.environ["HUB_ROBO"])
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return True, r.read().decode()
    except urllib.error.HTTPError as e:
        return False, f"HTTP {e.code}: {e.read().decode()[:300]}"
    except Exception as e:  # rede
        return False, str(e)


def main(args):
    if not args:
        print(__doc__)
        return 2
    if args[0] == "--execucao":
        ok, msg = enviar({"execucao": " ".join(args[1:])})
        print("execução registrada" if ok else f"ERRO ao registrar execução: {msg}")
        return 0 if ok else 1
    so_conferir = args[0] == "--conferir"
    falhas = 0
    for caminho in args[1:] if so_conferir else args:
        try:
            with open(caminho, encoding="utf-8") as f:
                d = json.load(f)
        except Exception as e:
            print(f"✗ {caminho}: JSON inválido ({e})")
            falhas += 1
            continue
        erros = conferir(d)
        if erros:
            falhas += 1
            print(f"✗ {caminho} ({d.get('operacao')}): {len(erros)} problema(s)")
            for e in erros:
                print("   -", e)
            continue
        if so_conferir:
            print(f"✓ {caminho} ({d['operacao']} {d['data_email']}) conferido")
            continue
        ok, msg = enviar(d)
        print(f"✓ {d['operacao']} {d['data_email']} gravado" if ok else f"✗ {d['operacao']}: ERRO ao gravar: {msg}")
        falhas += 0 if ok else 1
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
