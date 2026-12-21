default:
    @just --list

check:
    make ci

test:
    make test

fmt:
    make format

lint:
    make lint
