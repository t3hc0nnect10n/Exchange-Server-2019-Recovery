<a name="readme-top"></a>

<div align="center">
    
# Восстановление Exchange Server 2019 после утраты EDGE и SANDBOX-MAIL-1

</div>

## 📘 О документе

Документ представляет собой пошаговую техническую инструкцию по восстановлению инфраструктуры **Microsoft Exchange Server 2019** после безвозвратной утраты пограничного транспортного сервера **EDGE** и одного из серверов почтовых ящиков **MAIL-1**.

Восстановление рассматривается в условиях, когда объекты утраченных серверов сохранились в Active Directory, а единственным работоспособным сервером почтовых ящиков остался **MAIL-2**, на котором продолжает функционировать DAG с доступными копиями баз данных.

Основная задача — последовательно восстановить работоспособность почтовой инфраструктуры, вернуть оба сервера в штатную конфигурацию и обеспечить репликацию баз данных и корректную маршрутизацию почты.

В инструкции подробно разобраны:

- причины невозможности восстановления сервера на CU14 и доступные пути решения;
- подготовка и очистка DAG перед обновлением;
- обновление MAIL-2 до CU15 и установка обновления безопасности;
- восстановление или переустановка EDGE, настройка сертификатов и EdgeSync;
- проверка транспортной подсистемы и работоспособности почты;
- восстановление MAIL-1 с использованием режима `RecoverServer`;
- возвращение MAIL-1 в DAG, создание копий баз данных и распределение активных копий;
- назначение сертификатов и итоговая проверка инфраструктуры;
- типовые ошибки, их причины и способы устранения.

Материал построен в строгой последовательности выполнения работ. Для каждого этапа приведены необходимые команды PowerShell, проверки состояния компонентов, ожидаемые результаты и действия при отклонениях от штатного состояния.

**Результатом выполнения описанной процедуры** является восстановленная конфигурация Exchange Server 2019 CU15 с двумя серверами почтовых ящиков в DAG, работоспособным пограничным транспортным сервером EDGE, здоровыми копиями баз данных и проверенной отправкой и получением почты.

<div align="center">

![Exchange Server](https://img.shields.io/badge/Exchange-Server_2019-0078D4?style=for-the-badge&logo=microsoft-exchange&logoColor=white)
![Windows Server](https://img.shields.io/badge/Windows-Server-0078D4?style=for-the-badge&logo=windows&logoColor=white)
![PowerShell](https://img.shields.io/badge/PowerShell-Automation-5391FE?style=for-the-badge&logo=powershell&logoColor=white)
![DAG](https://img.shields.io/badge/DAG-Database_Group-2E8B57?style=for-the-badge)
![Recovery](https://img.shields.io/badge/Recovery-Exchange-orange?style=for-the-badge)

</div>

<details>
<summary><strong>Содержание</strong></summary>

- [1. Исходная ситуация и ключевое ограничение CU14](#1-исходная-ситуация-и-ключевое-ограничение-cu14)
  - [1.1. Почему восстановление на CU14 невозможно](#11-почему-восстановление-на-cu14-невозможно)
  - [1.2. Два допустимых пути восстановления](#12-два-допустимых-пути-восстановления)
  - [1.3. Путь A (по официальному KB)](#13-путь-a-по-официальному-kb)
  - [1.4. Путь B (применён в данном сценарии)](#14-путь-b-применён-в-данном-сценарии)
  - [1.5. Официальные источники и перечень файлов](#15-официальные-источники-и-перечень-файлов)
- [2. Общие принципы](#2-общие-принципы)
  - [2.1. Порядок работ](#21-порядок-работ)
  - [2.2. Подготовка каждого сервера перед установкой CU](#22-подготовка-каждого-сервера-перед-установкой-cu)
  - [2.3. Режим обслуживания](#23-режим-обслуживания)
  - [2.4. Extended Protection и SSL offloading](#24-extended-protection-и-ssl-offloading)
- [3. Подготовка DAG перед обновлением MAIL-2](#3-подготовка-dag-перед-обновлением-mail-2)
  - [3.1. Зафиксировать текущее состояние](#31-зафиксировать-текущее-состояние)
  - [3.2. Удалить копии баз данных на недоступном сервере](#32-удалить-копии-баз-данных-на-недоступном-сервере)
  - [3.3. Вывести сервер из DAG и удалить узел из кластера](#33-вывести-сервер-из-dag-и-удалить-узел-из-кластера)
- [4. Этап 1. Обновление MAIL-2 до CU15](#4-этап-1-обновление-mail-2-до-cu15)
  - [4.1. Зафиксировать исходное состояние](#41-зафиксировать-исходное-состояние)
  - [4.2. Обновления Windows](#42-обновления-windows)
  - [4.3. Проверка предусловий](#43-проверка-предусловий)
  - [4.4. Проверка Extended Protection и SSL offloading](#44-проверка-extended-protection-и-ssl-offloading)
  - [4.5. Подготовка Active Directory](#45-подготовка-active-directory)
  - [4.6. Убедиться, что очереди пусты и нет ошибок доставки](#46-убедиться-что-очереди-пусты-и-нет-ошибок-доставки)
  - [4.7. Установка CU15](#47-установка-cu15)
  - [4.8. Проверка после установки](#48-проверка-после-установки)
  - [4.9. Установка обновления безопасности SU](#49-установка-обновления-безопасности-su)
  - [4.10. Проверка версии после установки SU](#410-проверка-версии-после-установки-su)
  - [4.11. Запуск служб при необходимости](#411-запуск-служб-при-необходимости)
- [5. Этап 2. Восстановление EDGE до CU15](#5-этап-2-восстановление-edge-до-cu15)
  - [5.1. Установка CU15 на EDGE](#51-установка-cu15-на-edge)
    - [5.1.1. Создание виртуальной машины](#511-создание-виртуальной-машины)
    - [5.1.2. Настройка DNS-суффикса](#512-настройка-dns-суффикса)
    - [5.1.3. Обновления Windows](#513-обновления-windows)
    - [5.1.4. Установка компонентов](#514-установка-компонентов)
    - [5.1.5. Установка роли Edge Transport](#515-установка-роли-edge-transport)
    - [5.1.6. Запуск служб](#516-запуск-служб)
    - [5.1.7. Установка обновления безопасности SU](#517-установка-обновления-безопасности-su)
    - [5.1.8. Установка сертификата](#518-установка-сертификата)
    - [5.1.9. Создание подписки EdgeSync](#519-создание-подписки-edgesync)
    - [5.1.10. Запуск и проверка синхронизации](#5110-запуск-и-проверка-синхронизации)
    - [5.1.11. Установка Exchange DKIM Signer](#5111-установка-exchange-dkim-signer)
    - [5.1.12. Проверка работоспособности](#5112-проверка-работоспособности)
  - [5.2. Обновление до CU15 на EDGE](#52-обновление-до-cu15-на-edge)
    - [5.2.1. Обновления Windows](#521-обновления-windows)
    - [5.2.2. Проверка состояния перед обновлением](#522-проверка-состояния-перед-обновлением)
    - [5.2.3. Установка CU15](#523-установка-cu15)
    - [5.2.4. Запуск служб](#524-запуск-служб)
    - [5.2.5. Установка обновления безопасности SU](#525-установка-обновления-безопасности-su)
    - [5.2.6. Проверка версии](#526-проверка-версии)
    - [5.2.7. Проверка и исправление serialNumber в AD](#527-проверка-и-исправление-serialnumber-в-ad)
    - [5.2.8. Проверка подписки и синхронизации](#528-проверка-подписки-и-синхронизации)
  - [5.3. Диагностика типовых проблем этапа EDGE](#53-диагностика-типовых-проблем-этапа-edge)
  - [5.4. Чек-лист этапа EDGE](#54-чек-лист-этапа-edge)
- [6. Этап 3. Проверка почты до восстановления SANDBOX-MAIL-1](#6-этап-3-проверка-почты-до-восстановления-SANDBOX-MAIL-1)
  - [6.1. Проверка EdgeSync](#61-проверка-edgesync)
  - [6.2. Проверка приоритета агента DKIM](#62-проверка-приоритета-агента-dkim)
  - [6.3. Тест почты и подписи](#63-тест-почты-и-подписи)
- [7. Этап 4. Восстановление SANDBOX-MAIL-1 на CU15](#7-этап-4-восстановление-SANDBOX-MAIL-1-на-cu15)
  - [7.1. Требования к восстанавливаемой машине](#71-требования-к-восстанавливаемой-машине)
  - [7.2. Обновления Windows и проверка перезагрузки](#72-обновления-windows-и-проверка-перезагрузки)
  - [7.3. Проверка имени, FQDN и доверия](#73-проверка-имени-fqdn-и-доверия)
  - [7.4. Проверка watermark и остатков Search Foundation](#74-проверка-watermark-и-остатков-search-foundation)
  - [7.5. Подготовка объекта сервера в AD](#75-подготовка-объекта-сервера-в-ad)
  - [7.6. Повторная проверка DAG](#76-повторная-проверка-dag)
  - [7.7. Снять подписку EDGE перед восстановлением](#77-снять-подписку-edge-перед-восстановлением)
  - [7.8. Запуск восстановления](#78-запуск-восстановления)
  - [7.9. Проверка после установки](#79-проверка-после-установки)
  - [7.10. Установка SU](#710-установка-su)
  - [7.11. Запуск служб после установки](#711-запуск-служб-после-установки)
    - [7.11.1. Зафиксировать текущее состояние](#7111-зафиксировать-текущее-состояние)
    - [7.11.2. Установить автоматический тип запуска](#7112-установить-автоматический-тип-запуска)
    - [7.11.3. Запустить службы в требуемом порядке](#7113-запустить-службы-в-требуемом-порядке)
    - [7.11.4. Действия, если служба не запускается](#7114-действия-если-служба-не-запускается)
  - [7.12. Проверка Extended Protection](#712-проверка-extended-protection)
- [8. Этап 5. Переподписка EDGE, DAG, копии и распределение активных баз](#8-этап-5-переподписка-edge-dag-копии-и-распределение-активных-баз)
  - [8.1. Переподписка EDGE](#81-переподписка-edge)
  - [8.2. Ввод SANDBOX-MAIL-1 в DAG](#82-ввод-SANDBOX-MAIL-1-в-dag)
  - [8.3. Проверка состояния DAG](#83-проверка-состояния-dag)
  - [8.4. Добавление копий баз данных](#84-добавление-копий-баз-данных)
  - [8.5. Импорт и назначение сертификатов](#85-импорт-и-назначение-сертификатов)
  - [8.6. Распределение активных баз данных между серверами](#86-распределение-активных-баз-данных-между-серверами)
  - [8.7. Финальная проверка](#87-финальная-проверка)
- [9. Итоговое ожидаемое состояние](#9-итоговое-ожидаемое-состояние)
- [10. Типовые ошибки и решения](#10-типовые-ошибки-и-решения)
- [11. Чек-лист восстановления](#11-чек-лист-восстановления)

</details>

## 1. Исходная ситуация и ключевое ограничение CU14

Удалены (безвозвратно) виртуальные машины EDGE и SANDBOX-SANDBOX-MAIL-1. 
В AD объекты серверов сохранились. Остались SANDBOX-MAIL-2 (единственный рабочий сервер почтовых ящиков) и свидетель DAG на sandbox-DC.
Организация работает на Exchange Server 2019 CU14.

Состояние DAG на момент начала работ: DAG01 существует, SANDBOX-MAIL-1 числится недоступным членом, копии баз данных есть только на MAIL-2.

### 1.1. Почему восстановление на CU14 невозможно

Попытка выполнить Setup.exe `/m:RecoverServer` с носителем CU14 завершается ошибкой на этапе роли клиентского доступа.

```powershell
System.Management.Automation.ParameterBindingException: Не удается привязать параметр
ExtendedProtectionTokenChecking. Не удается преобразовать значение NULL в тип
ExtendedProtectionTokenCheckingMode. Допустимые значения: None; Allow; Require.
Ошибка в компоненте ClientAccessComponent
```

Это известный дефект CU14: значение переменной, используемой при создании виртуального каталога, не определено в Exchange Server 2019 CU14. Дефект исправлен в CU15.

Официальное описание и рекомендации Microsoft:

> [Статья](https://support.microsoft.com/ru-ru/servicing/exchange/server/cannot-convert-null-to-type-error-and-exchange-2019-cu14-recoverserver-fails)

Ключи `/DoNotEnableEP` и `/DoNotEnableEP_FEEndpoints` данную ошибку не обходят.
Проверены оба варианта и их комбинация: ошибка сохраняется, так как переменная формируется внутри установщика и не зависит от этих ключей.

### 1.2. Два допустимых пути восстановления

| Путь | Суть | Требуется | Ограничение |
|---|---|---|---|
| A. Официальный по KB Microsoft | RecoverServer на носителе CU13, затем обновление до CU14 | Носитель CU13 | Носитель CU13 часто недоступен в Центре загрузок и VLSC |
| B. Через CU15 | Обновить организацию до CU15, затем RecoverServer на CU15 | Носитель CU15 | Требуется окно обслуживания на обновление всех серверов |

### 1.3. Путь A (по официальному KB)

1. Скачать носитель CU13.
2. Подготовить машину с теми же характеристиками, что у утраченного сервера (см. раздел 7.1).
3. Установить предусловия CU13.
4. Задать serialNumber объекта сервера в AD.

```powershell
Set-ADObject "CN=SANDBOX-SANDBOX-MAIL-1,CN=Servers,CN=Exchange Administrative Group (FYDIBOHF23SPDLT),CN=Administrative Groups,CN=BitOrg,CN=Microsoft Exchange,CN=Services,CN=Configuration,DC=bit,DC=local" -Replace @{ SerialNumber="Version 15.2 (Build 31258.12)" }
```

5. Выполнить восстановление с носителя CU13.

```powershell
Setup.exe /m:RecoverServer /IAcceptExchangeServerLicenseTerms_DiagnosticDataOFF
```

6. Перезагрузить сервер.
7. Установить предусловия CU14 и выполнить обновление с носителя CU14.

```powershell
Setup.exe /m:upgrade /IAcceptExchangeServerLicenseTerms_DiagnosticDataOFF
```

### 1.4. Путь B (применён в данном сценарии)

Организация обновляется до CU15, затем SANDBOX-MAIL-1 восстанавливается с носителя CU15. Порядок строгий: подготовка DAG, обновление MAIL-2, восстановление EDGE, проверка почты, восстановление SANDBOX-MAIL-1, возврат в DAG.

### 1.5. Официальные источники и перечень файлов

Основная статья по обновлению Exchange до последнего накопительного пакета обновления:

- [Обновление Exchange до последнего накопительного пакета обновления](https://learn.microsoft.com/ru-ru/exchange/plan-and-deploy/install-cumulative-updates)

Из статьи есть переход к пошаговому руководству по обновлению, где выбирается текущая версия организации и планируемая.

- [Пошаговое руководство по обновлению Exchange](https://m365accelerator.microsoft.com/exchange/exchange-update)

Перед началом работ пройти руководство для своей пары версий и сверить шаги со сценарием.

Ключевые положения, учтенные в этой инструкции:

- каждый CU является полной установкой, установка предыдущих CU не требуется;
- учетная запись должна входить в Organization Management, при подготовке AD могут потребоваться права Enterprise Admins;
- перед установкой ознакомиться с заметками о выпуске и проверить системные требования;
- начиная с CU14 Setup включает Windows Extended Protection; в средах с SSL offloading предусмотрен отказ от включения EP;
- настройки конфигурационных файлов Exchange, IIS и параметры TLS/шифров ОС могут быть перезаписаны при установке CU, их необходимо сохранить заранее;
- после установки CU обязательна перезагрузка сервера;
- после обновления проверить дополнительные приложения, подключающиеся к Exchange: резервное копирование, архивирование, мониторинг.

Файлы, используемые в сценарии:

| Компонент | Файл | Источник |
|---|---|---|
| Накопительный пакет CU15 | ExchangeServer2019-x64-cu15.iso | Центр загрузок Microsoft, идентификатор 106402 |
| Обновление безопасности SU для CU15 | Exchange2019-KB5066367-x64-en.exe | Статья KB5066367 |

Проверить контрольную сумму образа CU15 до использования.

```powershell
(Get-FileHash "C:\DISTRIB\ExchangeServer2019-x64-cu15.iso" -Algorithm SHA256).Hash -eq "07C3FC1627DDE4B88CB8D25EAB5F16923CC12DAC014E5965B633FAC8FCA629AE"
```

Значение True подтверждает целостность образа.

## 2. Общие принципы

### 2.1. Порядок работ

1. Подготовка DAG: вывод недоступного SANDBOX-MAIL-1 и удаление его копий баз.
2. Обновление MAIL-2 до CU15 и установка SU.
3. Обновление EDGE до CU15 и установка SU.
4. Проверка работоспособности почты и EdgeSync.
5. Восстановление SANDBOX-MAIL-1 с носителя CU15 и установка SU.
6. Переподписка EDGE, возврат SANDBOX-MAIL-1 в DAG, копии баз, распределение активных копий, сертификаты.

### 2.2. Подготовка каждого сервера перед установкой CU

Последовательность одинаковая для любого сервера: обновления Windows, перезагрузка, проверка предусловий, подготовка AD при необходимости, установка CU, перезагрузка, установка SU, перезагрузка, проверка версии файлов, запуск служб при необходимости.

### 2.3. Режим обслуживания

| Состояние DAG | Maintenance mode |
|---|---|
| DAG рабочий, два и более серверов с копиями баз | Обязателен перед обновлением каждого участника |
| DAG развален, один сервер, копий нет | Не требуется, достаточно окна обслуживания |

### 2.4. Extended Protection и SSL offloading

Начиная с CU14 Setup включает Windows Extended Protection. Проверить готовность до обновления.

```powershell
Get-OWAVirtualDirectory -Server SANDBOX-MAIL-2 | ft Name, ExtendedProtectionTokenChecking
Get-ECPVirtualDirectory -Server SANDBOX-MAIL-2 | ft Name, ExtendedProtectionTokenChecking
Get-MapiVirtualDirectory -Server SANDBOX-MAIL-2 | ft Name, ExtendedProtectionTokenChecking
Get-WebServicesVirtualDirectory -Server SANDBOX-MAIL-2 | ft Name, ExtendedProtectionTokenChecking
Get-OABVirtualDirectory -Server SANDBOX-MAIL-2 | ft Name, ExtendedProtectionTokenChecking
Get-ActiveSyncVirtualDirectory -Server SANDBOX-MAIL-2 | ft Name, ExtendedProtectionTokenChecking
Get-PowerShellVirtualDirectory -Server SANDBOX-MAIL-2 | ft Name, ExtendedProtectionTokenChecking
```

Признак наличия SSL offloading: клиентам отдается сертификат, выданный не Exchange (сертификат балансировщика), либо адрес в DNS указывает не на сервер Exchange.

```powershell
Resolve-DnsName mail.cmdlets.ru
```

Если используется SSL offloading, Extended Protection с ним несовместим, требуется отказаться от его включения при установке. 
Если SSL offloading не используется, дополнительных действий не требуется.

Проверку готовности организации к Extended Protection выполнить через пошаговое руководство по обновлению Exchange.

- [Пошаговое руководство по обновлению Exchange](https://m365accelerator.microsoft.com/exchange/exchange-update)

Руководство формирует перечень действий для выбранной пары версий, например с CU13 на CU15. Из него следует:

- перевести сервер в режим обслуживания перед установкой CU и вывести из него после проверки служб;
- установить последнее применимое обновление безопасности SU;
- перезагрузить сервер, даже если перезагрузка не запрошена;
- проверить, что службы Exchange вернулись в ранее зафиксированное состояние;
- проверить дополнительные приложения, подключающиеся к Exchange.

> [!IMPORTANT]
> Требование режима обслуживания относится к рабочему DAG с копиями баз на нескольких серверах.
> Если DAG развален и сервер один, режим обслуживания не применяется, выполняется только окно обслуживания. Это отражено в разделе 2.3.

## 3. Подготовка DAG перед обновлением MAIL-2

Перед обновлением сервера почтовых ящиков из DAG необходимо удалить недоступного члена (SANDBOX-MAIL-1) и его копии баз данных.
Иначе группа доступности находится в разбитом состоянии, а обновление выполняется при несуществующем участнике.

### 3.1. Зафиксировать текущее состояние

Где выполнять: на MAIL-2.

Цель: зафиксировать конфигурацию DAG до начала работ, чтобы точно определить, что подлежит удалению, и сохранить снимок состояния для протокола и последующего сравнения.

```powershell
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$log = "C:\PreDagCleanup-MAIL-2-$stamp.txt"

Start-Transcript -Path $log -Force

Get-DatabaseAvailabilityGroup DAG01 -Status | fl Name, Servers, OperationalServers, PrimaryActiveManager
Get-ClusterNode | ft Name, State
Get-MailboxDatabase -Status | ft Name, Servers, MountedOnServer, Mounted
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status, ActiveDatabaseCopy, CopyQueueLength, ReplayQueueLength
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize

Stop-Transcript
```

Файл снимка сохраняется в C:\PreDagCleanup-MAIL-2-<дата>.txt.

Возможные состояния и что они означают:

| Состояние | Что означает | Дальнейшие действия |
|---|---|---|
| В Servers присутствует SANDBOX-SANDBOX-MAIL-1, в кластере узел в состоянии Down, у баз есть копии на SANDBOX-MAIL-1 | SANDBOX-MAIL-1 числится членом DAG, копии сохранены в конфигурации | Переходить к разделу 3.2 |
| В Servers присутствует SANDBOX-SANDBOX-MAIL-1, но копий баз на нем нет | Членство в DAG осталось, копии уже удалены | Пропустить 3.2, перейти к 3.3 |
| В Servers только SANDBOX-MAIL-2, узла SANDBOX-MAIL-1 в кластере нет | DAG уже очищен ранее | Раздел 3 выполнен, переходить к разделу 4 |

Ожидаемые значения при первом выполнении:

| Проверка | Ожидаемое значение |
|---|---|
| Get-DatabaseAvailabilityGroup Servers | присутствуют SANDBOX-MAIL-2 и SANDBOX-SANDBOX-MAIL-1 |
| Get-ClusterNode | SANDBOX-MAIL-2 в состоянии Up, SANDBOX-SANDBOX-MAIL-1 в состоянии Down |
| Get-MailboxDatabase MountedOnServer | базы смонтированы на MAIL-2 |
| Get-MailboxDatabaseCopyStatus | присутствуют пассивные копии на SANDBOX-MAIL-1 |
| Get-Queue | очередей с сообщениями нет |

Отклонения, требующие внимания:

- Баз данных нет или они не смонтированы на MAIL-2. Проверить состояние копий и при необходимости смонтировать до начала работ.

```powershell
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status
Mount-Database -Identity DB_HDD_1 -ErrorAction SilentlyContinue
Mount-Database -Identity DB_HDD_2 -ErrorAction SilentlyContinue
```

- В очередях есть сообщения с заполненным LastError. Выяснить причину до начала работ по DAG.

```powershell
Get-Queue | Where-Object { $_.LastError -ne $null } | fl Identity, NextHopDomain, Status, MessageCount, LastError
```

- Кластерная служба не запущена на MAIL-2. Проверить и запустить.

```powershell
Get-Service ClusSvc | ft Name, Status, StartType
Start-Service ClusSvc -ErrorAction SilentlyContinue
```

> [!IMPORTANT]
> Переходить к следующему шагу только после того, как зафиксировано состояние и определено, требуется ли удаление копий и вывод сервера из DAG.

### 3.2. Удалить копии баз данных на недоступном сервере

```powershell
Remove-MailboxDatabaseCopy -Identity DB_HDD_1\SANDBOX-SANDBOX-MAIL-1 -Confirm:$false
Remove-MailboxDatabaseCopy -Identity DB_HDD_2\SANDBOX-SANDBOX-MAIL-1 -Confirm:$false
Get-MailboxDatabase -Status | ft Name, Servers
```
> [!NOTE]
> Предупреждения об ошибках `RPC` и доступе к реестру ожидаемы, так как сервер недоступен. Главное, чтобы копия исчезла из конфигурации.

### 3.3. Вывести сервер из DAG и удалить узел из кластера

```powershell
Remove-DatabaseAvailabilityGroupServer -Identity DAG01 -MailboxServer SANDBOX-SANDBOX-MAIL-1 -ConfigurationOnly -Confirm:$false
Remove-ClusterNode -Name SANDBOX-SANDBOX-MAIL-1 -Force -ErrorAction SilentlyContinue
Get-DatabaseAvailabilityGroup DAG01 | fl Name, Servers
Get-ClusterNode | ft Name, State
```

Ожидается, что в Servers останется только SANDBOX-MAIL-2, а в кластере только активные узлы.

> [!IMPORTANT]
> Если ранее выполнялся откат снапшота контроллера домена, членство в DAG и копии баз могут вернуться в прежнее состояние.
> В этом случае процедуру необходимо повторить перед восстановлением SANDBOX-MAIL-1.

## 4. Этап 1. Обновление MAIL-2 до CU15

### 4.1. Зафиксировать исходное состояние

Цель: сохранить состояние сервера и DAG до обновления, чтобы после установки сравнить результат и своевременно выявить отклонения. Вывод сохраняется в файл.

```powershell
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$log = "C:\PreUpgrade-MAIL-2-$stamp.txt"

Start-Transcript -Path $log -Force

Get-ExchangeServer | ft Name, ServerRole, AdminDisplayVersion
Get-Command ExSetup.exe | ForEach-Object { $_.FileVersionInfo.FileVersion }
Get-DatabaseAvailabilityGroup DAG01 -Status | fl Name, Servers, OperationalServers, PrimaryActiveManager
Get-ClusterNode | ft Name, State
Get-MailboxDatabase -Status | ft Name, MountedOnServer, Mounted, ActivationPreference
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status, CopyQueueLength, ReplayQueueLength
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
Test-ServiceHealth

Stop-Transcript
```

Файл снимка сохраняется в C:\PreUpgrade-MAIL-2-<дата>.txt и используется для сравнения после установки.

Ожидаемое состояние перед обновлением:

| Проверка | Ожидаемое значение |
|---|---|
| AdminDisplayVersion | текущий накопительный пакет организации, например 15.2 (Build 1544.4) для CU14 |
| FileVersion | текущая сборка файлов Exchange |
| DAG Servers | только SANDBOX-MAIL-2, SANDBOX-MAIL-1 уже выведен |
| OperationalServers | только SANDBOX-MAIL-2 |
| PrimaryActiveManager | SANDBOX-MAIL-2 |
| Get-ClusterNode | SANDBOX-MAIL-2 в состоянии Up, узла SANDBOX-MAIL-1 нет |
| Get-MailboxDatabase | базы смонтированы на MAIL-2 |
| Get-MailboxDatabaseCopyStatus | копии только на MAIL-2, статус Mounted |
| Get-Queue | очередей с сообщениями нет |
| Test-ServiceHealth | RequiredServicesRunning равно True |

Действия при отклонениях:

- SANDBOX-MAIL-1 все еще числится в DAG или кластере. Вернуться к разделу 3 и повторить вывод сервера из DAG.
- Базы данных не смонтированы или копии в статусе, отличном от `Mounted` и `Healthy`. Устранить до обновления.

```powershell
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status, CopyQueueLength, ReplayQueueLength
Mount-Database -Identity DB_HDD_1 -ErrorAction SilentlyContinue
Mount-Database -Identity DB_HDD_2 -ErrorAction SilentlyContinue
```

- В очередях есть сообщения. Дождаться доставки или выяснить причину задержки.

```powershell
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
Get-MessageTrackingLog -Start (Get-Date).AddHours(-1) | ft Timestamp, EventId, Recipients, MessageSubject, RecipientStatus -AutoSize
```

- Test-ServiceHealth показывает ошибку. Проверить список незапущенных служб и запустить их до обновления.

```powershell
Test-ServiceHealth
Get-Service MSExchangeIS, MSExchangeRPC, MSExchangeServiceHost, MSExchangeTransport, MSExchangeRepl, MSExchangeEdgeSync | ft Name, Status, StartType
```

> [!IMPORTANT]
> Переходить к следующему шагу только при соответствии состояния ожидаемым значениям.
> Снимок состояния сохранить: он понадобится для сравнения после установки и для протокола работ.

### 4.2. Обновления Windows

Цель: привести операционную систему к актуальному уровню до установки CU. Setup проверяет версии системных файлов и компонентов, при устаревшей ОС возможны ошибки на этапе анализа предусловий.

Порядок:

1. Открыть центр обновления Windows.
2. Установить все доступные обновления.
3. Перезагрузить сервер.

После перезагрузки проверить сборку ОС и отсутствие ожидающей перезагрузки.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" | Select-Object ProductName, CurrentBuild, UBR, DisplayVersion
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10 | ft HotFixID, InstalledOn, Description
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending" -ErrorAction SilentlyContinue
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired" -ErrorAction SilentlyContinue
```

Ожидаемые значения:

| Проверка | Ожидаемое значение |
|---|---|
| ProductName | Windows Server 2019 Standard |
| CurrentBuild | 17763 |
| UBR | актуальное значение, соответствующее последнему установленному обновлению |
| Get-HotFix | последние обновления установлены недавно, список содержит свежие KB |
| PendingFileRenameOperations | значение отсутствует |
| Component Based Servicing RebootPending | значение отсутствует |
| WindowsUpdate RebootRequired | значение отсутствует |

Действия при отклонениях:

- Значение `PendingFileRenameOperations` присутствует. Перезагрузить сервер и проверить повторно.

```powershell
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
```

- Записи остаются и после перезагрузки. Как правило, это файлы драйверов печати в путях spool\V4Dirs. Удалить свойство с предварительным бэкапом ветки реестра.

```powershell
reg export "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" C:\Backup-SessionManager.reg /y
Remove-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -Force
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
```

- Список Get-HotFix не содержит свежих обновлений. Повторить поиск обновлений в центре обновления Windows и установить найденные.

Не запускать установку CU при наличии значения `PendingFileRenameOperations`: Setup остановится с ошибкой об ожидающей перезагрузке.

### 4.3. Проверка предусловий

Цель: убедиться, что установлены компоненты, требуемые CU15, и достаточно дискового пространства.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" -ErrorAction SilentlyContinue | Select-Object Release, Version
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" | Where-Object { $_.DisplayName -like "*Visual C++*" } | Select-Object DisplayName, DisplayVersion | Sort-Object DisplayName | ft -AutoSize
$d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$freeGB = [math]::Round($d.FreeSpace / 1GB, 2)
[pscustomobject]@{
    Диск = $d.DeviceID
    ВсегоГБ = [math]::Round($d.Size / 1GB, 2)
    ЗанятоГБ = [math]::Round(($d.Size - $d.FreeSpace) / 1GB, 2)
    СвободноГБ = $freeGB
    ДостаточноДляCU = if ($freeGB -ge 10) { "Да" } else { "Нет" }
} | Format-List
```

Ожидаемые значения:

| Проверка | Ожидаемое значение | Значение параметра |
|---|---|---|
| .NET Framework | версия 4.8 или выше | Release не ниже 528040, Version вида 4.8.xxxxx |
| Visual C++ 2012 | установлен | версия 11.0.61030 |
| Visual C++ 2013 | установлен | версия 12.0.21005 |
| Visual C++ 2015 или 2022 | при наличии | версия 14.x |
| Свободное место на диске C | не менее 10 ГБ | столбец Free в выводе Get-PSDrive |

Действия при отклонениях:

- Release .NET меньше 528040. Установить .NET Framework 4.8, перезагрузить сервер и проверить повторно.
- Отсутствует Visual C++ 2012 или 2013. Установить соответствующий распространяемый пакет с официального сайта Microsoft и перезагрузить сервер.
- Свободного места меньше 10 ГБ. Освободить место на диске и проверить повторно.

> [!IMPORTANT]
> Переходить к подготовке Active Directory и установке CU только при соответствии всем ожидаемым значениям.

### 4.4. Проверка Extended Protection и SSL offloading

Выполнить проверки из раздела 2.4 для MAIL-2 и сохранить значения, чтобы после установки сверить их повторно.

### 4.5. Подготовка Active Directory

Для CU15 изменения схемы не требуются, изменения конфигурации AD требуются.
Подготовку выполнить с носителя CU15 из командной строки от администратора под учетной записью с правами Enterprise Admins.

```powershell
Setup.exe /PrepareAD /IAcceptExchangeServerLicenseTerms_DiagnosticDataOFF
```

Проверить результат.

```powershell
Get-ADObject -Identity "CN=Microsoft Exchange,CN=Services,CN=Configuration,DC=bit,DC=local" -Properties objectVersion, msExchProductID | fl objectVersion, msExchProductID
```

### 4.6. Убедиться, что очереди пусты и нет ошибок доставки

Цель: убедиться, что транспорт работает штатно и на сервере нет застрявших сообщений до начала обновления. 
Останавливать почту для этой проверки не требуется: в нормальном режиме очереди пусты, сообщения проходят через сервер за секунды.

Проверка выполняется на обновляемом сервере MAIL-2.

```powershell
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
Get-Queue | Where-Object { $_.MessageCount -gt 0 } | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
```

Ожидается отсутствие сообщений во всех очередях, поле MessageCount равно нулю.

Дополнительно проверить очереди на EDGE, чтобы исключить накопление почты на периметре.

```powershell
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
```

Действия при отклонениях:

- В очередях есть сообщения с заполненным `LastError`. Это признак проблемы доставки. Выяснить причину и устранить до обновления.

```powershell
Get-Queue | Where-Object { $_.LastError -ne $null } | fl Identity, NextHopDomain, Status, MessageCount, LastError
Get-MessageTrackingLog -Start (Get-Date).AddHours(-1) -EventId FAIL,DEFER | ft Timestamp, EventId, Recipients, RecipientStatus -AutoSize
```

- Сообщения присутствуют, но ошибок нет, статус `Connecting` или `Active`. Как правило, это нормальный транзит. Дождаться, пока очередь опустеет, и проверить повторно.
- Очередь не уменьшается длительное время. Проверить доступность следующего узла маршрутизации и состояние коннекторов.

```powershell
Get-SendConnector | ft Name, AddressSpaces, SourceTransportServers, Enabled
Test-NetConnection SANDBOX-EDGE.bit.local -Port 25
```

> [!IMPORTANT]
> Во время установки CU служба MSExchangeTransport останавливается, поэтому почта временно не обрабатывается.
> Это ожидаемо и планируется как окно обслуживания.
> После установки и запуска служб накопившиеся сообщения доставляются автоматически.

### 4.7. Установка CU15

Запускать из командной строки, не из PowerShell. Окно консоли должно быть широким, не менее 200 символов.
Установка выполняется с носителя CU15 **ExchangeServer2019-x64-cu15.iso**, смонтированного как диск.

```cmd
mode con: cols=200 lines=50
Setup.exe /mode:Upgrade /IAcceptExchangeServerLicenseTerms_DiagnosticDataOFF
```
Установка занимает от 30 до 60 минут, сопровождается перезапуском служб. По завершении перезагрузить сервер.

> [!IMPORTANT]
> Параметр `/Role` для операции Upgrade недопустим. Для обновления существующего сервера достаточно `/mode:Upgrade`.

### 4.8. Проверка после установки

Перезагрузить сервер после завершения установки CU15, затем выполнить проверки.

```powershell
Get-ExchangeServer | ft Name, ServerRole, AdminDisplayVersion
Get-Command ExSetup.exe | ForEach-Object { $_.FileVersionInfo.FileVersion }
Test-ServiceHealth
Get-MailboxDatabase | ft Name, MountedOnServer, Mounted
Get-Queue | ft Identity, Status, MessageCount, LastError -AutoSize
```

Ожидаемые результаты после установки CU15 (до установки SU):

| Проверка | Ожидаемое значение |
|---|---|
| AdminDisplayVersion | 15.2 (Build 1748.10) |
| FileVersion | 15.02.1748.010 |
| Test-ServiceHealth | RequiredServicesRunning равно True, ServicesNotRunning пусто |
| Get-MailboxDatabase | базы смонтированы на MAIL-2 |
| Get-Queue | очередей с сообщениями нет |

Действия при отклонениях:

- Службы не запущены. Запустить вручную в порядке, указанном в разделе 4.11.
- Версия не соответствует ожидаемой. Проверить завершение установки по журналу.

```powershell
Get-Content C:\ExchangeSetupLogs\ExchangeSetup.log -Tail 60
```

- База данных не смонтирована. Проверить состояние копий и при необходимости смонтировать.

```powershell
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status
Mount-Database -Identity DB_HDD_1
Mount-Database -Identity DB_HDD_2
```

- Найдены сообщения в очередях. Проверить причину задержки.

```powershell
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
```

> [!IMPORTANT]
> Переходить к установке SU (раздел 4.9) только после успешного прохождения всех проверок.

### 4.9. Установка обновления безопасности SU

Обновление безопасности KB5066367 для Exchange Server 2019 CU15. Описание и файл обновления:

> [Security update for Microsoft Exchange Server 2019 CU15 (KB5066367)](https://support.microsoft.com/en-us/servicing/exchange/server/hotfix/2025/description-of-the-security-update-for-microsoft-exchange-server-2019-cu15-october-14-2025-kb5066367)

Запустить файл от имени администратора: правой кнопкой мыши по **Exchange2019-KB5066367-x64-en.exe**, затем «Запуск от имени администратора». Дождаться завершения установки.

> [!IMPORTANT]
> Официальная рекомендация Microsoft — устанавливать обновление из командной строки с повышенными правами (для пакета .msp указывается полный путь к файлу).
> Установка запуском exe от имени администратора также выполняется с повышенными правами и применяется в данном сценарии.
> Обязательное условие — повышенные права, иначе обновление может установиться, но сервер не будет защищен.

Затем перезагрузить сервер, даже если перезагрузка не запрошена.

Проверить версию файлов и состояние служб.

```powershell
Get-Command ExSetup.exe | ForEach-Object { $_.FileVersionInfo.FileVersion }
Test-ServiceHealth
```

> [!NOTE]
> Ожидается FileVersion вида 15.02.1748.039.

### 4.10. Проверка версии после установки SU

Проверить фактическую версию файлов Exchange и состояние служб.

```powershell
Get-Command ExSetup.exe | ForEach-Object { $_.FileVersionInfo.FileVersion }
Get-ExchangeServer | ft Name, ServerRole, AdminDisplayVersion
Test-ServiceHealth
```

Ожидаемые результаты после установки SU:

| Проверка | Ожидаемое значение | Что означает |
|---|---|---|
| FileVersion | 15.02.1748.039 | фактическая версия сборки Exchange на диске сервера |
| AdminDisplayVersion | 15.2 (Build 1748.10) | уровень CU, зафиксированный в объекте сервера в AD |
| Test-ServiceHealth | RequiredServicesRunning равно True | все обязательные службы запущены |

Почему значения различаются. `FileVersion` берется из файлов Exchange на диске и отражает полную сборку, включая установленное обновление безопасности. 
`AdminDisplayVersion` формируется из атрибута serialNumber объекта сервера в AD, где фиксируется уровень накопительного пакета (CU), а уровень SU не отражается. 
Поэтому после установки CU15 со значением `FileVersion 15.02.1748.039` поле `AdminDisplayVersion` остается `15.2 (Build 1748.10)`. Это штатное поведение, расхождение не является ошибкой.

Дополнительно убедиться, что обновление безопасности зарегистрировано в системе.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "*KB5066367*" } | Select-Object DisplayName, DisplayVersion, InstallDate
```

Ожидается запись с наименованием обновления безопасности для Exchange Server 2019 и идентификатором KB5066367.

Действия при отклонениях:

- FileVersion не равен 15.02.1748.039. Проверить, установлено ли обновление (команда выше). Если записи нет, повторить установку SU. Если запись есть, проверить журнал установки.

```powershell
Get-Content C:\ExchangeSetupLogs\ExchangeSetup.log -Tail 60
```

- Службы не запущены. Запустить вручную в порядке, указанном в разделе 4.11.
- Тест состояния служб показывает ошибку. Проверить журнал приложения.

```powershell
Get-EventLog -LogName Application -Newest 30 | Where-Object { $_.EntryType -eq "Error" } | fl TimeGenerated, Source, Message
```

> [!IMPORTANT]
> Следующий шаг выполнять только при `FileVersion` равном `15.02.1748.039` и успешном тесте состояния служб.

### 4.11. Запуск служб при необходимости

После установки CU или SU службы могут не запускаться автоматически. Проверить `StartType` и запустить вручную в правильном порядке.

```powershell
Get-Service MSExchangeIS, MSExchangeRPC, MSExchangeServiceHost, MSExchangeDelivery, MSExchangeSubmission, MSExchangeThrottling, MSExchangeMailboxReplication, MSExchangeTransport | ft Name, Status, StartType

'MSExchangeADTopology','MSExchangeServiceHost','MSExchangeIS','MSExchangeRPC','MSExchangeDelivery','MSExchangeSubmission','MSExchangeThrottling','MSExchangeMailboxReplication','MSExchangeTransport','MSExchangeTransportLogSearch','MSExchangeRepl','MSExchangeMailboxAssistants' | ForEach-Object { Set-Service -Name $_ -StartupType Automatic -ErrorAction SilentlyContinue }

Start-Service MSExchangeServiceHost
Start-Sleep -Seconds 10
Start-Service MSExchangeIS
Start-Sleep -Seconds 15
Start-Service MSExchangeRPC
Start-Service MSExchangeDelivery
Start-Service MSExchangeSubmission
Start-Service MSExchangeThrottling
Start-Service MSExchangeMailboxReplication
Start-Service MSExchangeTransport -ErrorAction SilentlyContinue
Start-Service MSExchangeTransportLogSearch -ErrorAction SilentlyContinue
Start-Service MSExchangeEdgeSync -ErrorAction SilentlyContinue
Test-ServiceHealth
```

## 5. Этап 2. Восстановление EDGE до CU15

Раздел приводит пограничный транспортный сервер к версии CU15. Применяется один из двух вариантов, одновременно они не выполняются.

- **5.1. Установка CU15 на EDGE.**  
  Применяется, если сервер утрачен вместе с виртуальной машиной.  
  Сервер создаётся с нуля с носителя CU15, настраивается сертификат, создаётся подписка EdgeSync, устанавливается DKIM Signer, выполняется проверка почты.

- **5.2. Обновление до CU15 на EDGE.**  
  Применяется, если сервер существует и работает на более старом накопительном пакете, например на CU14.  
  Установка выполняется поверх текущей версии, настройки сервера сохраняются, дополнительно требуется проверка подписки и синхронизации.

Носитель во всех случаях один: **ExchangeServer2019-x64-cu15.iso**

### 5.1. Установка CU15 на EDGE

Применяется, если виртуальная машина EDGE утрачена.

Edge Transport не поддерживает режим восстановления /m:RecoverServer. Сервер устанавливается с нуля, объект сервера в конфигурации Exchange создается подпиской EdgeSync.

Edge Transport не вводится в домен. Он использует внутренний DNS, но остается в рабочей группе.

#### 5.1.1. Создание виртуальной машины

Создать виртуальную машину:

- ОС: Windows Server 2019 Standard x64;
- Имя: SANDBOX-EDGE;
- IP-адрес: статический, например 10.1.33.25;
- DNS-сервер: внутренний контроллер домена, например 10.1.33.22.

#### 5.1.2. Настройка DNS-суффикса

До установки Exchange задать первичный DNS-суффикс компьютера: System Properties, Computer Name, Change, More, Primary DNS suffix, значение bit.local. Либо через реестр.

```powershell
HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Domain = bit.local
HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\NV Domain = bit.local
```

Проверить после перезагрузки.

```powershell
hostname
[System.Net.Dns]::GetHostByName($env:COMPUTERNAME).HostName
ipconfig /all
```

Ожидается SANDBOX-EDGE и SANDBOX-EDGE.bit.local, DNS-суффикс bit.local.

> [!IMPORTANT]
> Неверный DNS-суффикс ломает привязку объекта сервера в AD и подписку EdgeSync.
> На практике это проявлялось ошибкой «Сервер LDAP недоступен» и циклическим падением службы **MSExchangeEdgeCredential**, что привело к пересозданию виртуальной машины.
> Поэтому DNS-суффикс проверяется до установки роли Edge Transport, а не после. 
> Изменение суффикса на уже установленном Exchange приводит к рассинхронизации объекта сервера в AD и локального экземпляра ADAM, и устраняется только переустановкой сервера.

#### 5.1.3. Обновления Windows

Цель: привести операционную систему к актуальному уровню до установки CU.

1. Открыть центр обновления Windows и установить все доступные обновления.
2. Перезагрузить сервер.
3. Проверить сборку ОС и отсутствие ожидающей перезагрузки.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" | Select-Object ProductName, CurrentBuild, UBR, DisplayVersion
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10 | ft HotFixID, InstalledOn, Description
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending" -ErrorAction SilentlyContinue
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired" -ErrorAction SilentlyContinue
```

Ожидается Windows Server 2019 Standard, сборка 17763, свежие обновления в списке, отсутствие значения `PendingFileRenameOperations` и признаков ожидающей перезагрузки.

При наличии значения `PendingFileRenameOperations` перезагрузить сервер и проверить повторно. Если записи остаются (обычно это драйверы печати в путях spool\V4Dirs), удалить свойство с бэкапом ветки реестра.

```powershell
reg export "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" C:\Backup-SessionManager.reg /y
Remove-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -Force
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
```

#### 5.1.4. Установка компонентов

Требуемые компоненты:

- [Поддерживаемые версии .NET Framework](https://learn.microsoft.com/ru-ru/exchange/plan-and-deploy/supportability-matrix#net-framework)
- [Распространяемый пакет Visual C++ для Visual Studio 2012](https://www.microsoft.com/en-us/download/details.aspx?id=30679)
- [Пакет Распространяемый компонент Visual C++ для Visual Studio 2013](https://support.microsoft.com/ru-ru/servicing/visual-studio/update/2020/11/update-for-visual-c-2013-redistributable-package)

Служба каталогов ADLDS устанавливается компонентом Windows.

```powershell
Install-WindowsFeature ADLDS
```

Проверить установленные компоненты и свободное место.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" -ErrorAction SilentlyContinue | Select-Object Release, Version
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" | Where-Object { $_.DisplayName -like "*Visual C++*" } | Select-Object DisplayName, DisplayVersion | Sort-Object DisplayName | ft -AutoSize
Get-WindowsFeature ADLDS | ft Name, InstallState

$d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$freeGB = [math]::Round($d.FreeSpace / 1GB, 2)
[pscustomobject]@{
    Диск = $d.DeviceID
    ВсегоГБ = [math]::Round($d.Size / 1GB, 2)
    ЗанятоГБ = [math]::Round(($d.Size - $d.FreeSpace) / 1GB, 2)
    СвободноГБ = $freeGB
    ДостаточноДляCU = if ($freeGB -ge 10) { "Да" } else { "Нет" }
} | Format-List
```

> [!NOTE]
> Ожидается .NET 4.8 или выше, Visual C++ 2012 и 2013, ADLDS в состоянии `Installed`, поле `ДостаточноДляCU` равно `Да`.

#### 5.1.5. Установка роли Edge Transport

Запускать из командной строки от администратора, из каталога с носителем CU15.

```powershell
mode con: cols=200 lines=50
Setup.exe /mode:Install /Role:EdgeTransport /IAcceptExchangeServerLicenseTerms_DiagnosticDataOFF
```

> [!NOTE]
> По завершении перезагрузить сервер.

#### 5.1.6. Запуск служб

Если службы Edge после установки не запускаются автоматически. Запустить вручную в указанном порядке.

```powershell
Start-Service MSExchangeEdgeCredential
Start-Sleep -Seconds 15
Start-Service MSExchangeTransport
Start-Sleep -Seconds 10
Start-Service MSExchangeTransportLogSearch
Test-ServiceHealth
```

Ожидается `RequiredServicesRunning` равное `True`, `ServicesNotRunning` пусто.

Если служба **MSExchangeEdgeCredential** не запускается, проверить имя компьютера, DNS-суффикс и доверие к контроллеру домена, затем перезагрузить сервер и повторить запуск.

```powershell
hostname
[System.Net.Dns]::GetHostByName($env:COMPUTERNAME).HostName
nltest /sc_verify:bit.local
```

#### 5.1.7. Установка обновления безопасности SU

Обновление безопасности KB5066367 для Exchange Server 2019 CU15. Описание и файл обновления:

> [Security update for Microsoft Exchange Server 2019 CU15 (KB5066367)](https://support.microsoft.com/en-us/servicing/exchange/server/hotfix/2025/description-of-the-security-update-for-microsoft-exchange-server-2019-cu15-october-14-2025-kb5066367)

Запустить файл **Exchange2019-KB5066367-x64-en.exe** от имени администратора: правой кнопкой мыши, затем «Запуск от имени администратора». Дождаться завершения установки.

> [!IMPORTANT]
> Примечание: официальная рекомендация Microsoft — устанавливать обновление из командной строки с повышенными правами.
> Запуск файла от имени администратора также выполняется с повышенными правами и применяется в данном сценарии.
> Обязательное условие — повышенные права, иначе обновление может установиться, но сервер не будет защищен.

Затем перезагрузить сервер, даже если перезагрузка не запрошена, и запустить службы вручную.

```powershell
Start-Service MSExchangeEdgeCredential
Start-Sleep -Seconds 15
Start-Service MSExchangeTransport
Start-Sleep -Seconds 10
Start-Service MSExchangeTransportLogSearch
Test-ServiceHealth
Get-Command ExSetup.exe | ForEach-Object { $_.FileVersionInfo.FileVersion }
```

> [!NOTE]
> Ожидается FileVersion вида 15.02.1748.039 и `RequiredServicesRunning` равное `True`.

#### 5.1.8. Установка сертификата

Импортировать PFX-сертификат в хранилище «Доверенные корневые центры сертификации» локального компьютера: **certlm.msc**, Доверенные корневые центры сертификации, Сертификаты, Импорт, выбрать PFX, указать пароль.

```powershell
Get-ChildItem Cert:\LocalMachine\Root | ft Thumbprint, Subject, NotAfter
Get-ExchangeCertificate | ft Thumbprint, Subject, CertificateDomains, Services, NotAfter
```

Для SMTP Edge и LDAPS на порту 50636 нужен сертификат с корректным именем. Если сертификат содержит только CN без SAN, пересоздать его.

```powershell
$newCert = New-ExchangeCertificate -SubjectName "CN=SANDBOX-EDGE.bit.local" -DomainName SANDBOX-EDGE.bit.local, SANDBOX-EDGE -Services SMTP -PrivateKeyExportable $true -Force
Enable-ExchangeCertificate -Thumbprint $newCert.Thumbprint -Services SMTP
Restart-Service ADAM_MSExchange
Restart-Service MSExchangeTransport
```

Проверить сертификат на порту 50636 с сервера почтовых ящиков.

```powershell
$tcp = New-Object System.Net.Sockets.TcpClient
$tcp.Connect("SANDBOX-EDGE.bit.local", 50636)
$ssl = New-Object System.Net.Security.SslStream($tcp.GetStream(), $false, {$true})
$ssl.AuthenticateAsClient("SANDBOX-EDGE.bit.local")
$cert = [System.Security.Cryptography.X509Certificates.X509Certificate2]$ssl.RemoteCertificate
$cert | fl Subject, Thumbprint
$cert.Extensions | Where-Object {$_.Oid.Value -eq "2.5.29.17"} | ForEach-Object { "SAN: " + $_.Format($false) }
$tcp.Close()
```

#### 5.1.9. Создание подписки EdgeSync

На Edge сформировать файл подписки.

```powershell
New-EdgeSubscription -FileName "C:\EdgeSubscription.xml"
```

Параметр `FileName` доступен только на Edge вне организации. Если команда возвращает ошибку о невозможности указать `FileName`, нарушено состояние Edge.

Перенести файл на MAIL-2 и импортировать подписку.

```powershell
New-EdgeSubscription -FileData ([byte[]]$(Get-Content -Path "C:\EdgeSubscription.xml" -Encoding Byte -ReadCount 0)) -Site "Default-First-Site-Name"
Get-EdgeSubscription | fl Name, Domain
```

#### 5.1.10. Запуск и проверка синхронизации

```powershell
Start-EdgeSynchronization
Start-Sleep -Seconds 60
Test-EdgeSynchronization -FullCompareMode
Get-SendConnector | ft Name, AddressSpaces, SourceTransportServers, SmartHosts, Enabled -AutoSize
Test-NetConnection SANDBOX-EDGE.bit.local -Port 50636
```

Ожидаемые значения:

| Параметр | Ожидаемое значение |
|---|---|
| SyncStatus | Normal |
| LeaseHolder | CN=SANDBOX-MAIL-2 |
| CredentialRecords | не менее 6 |
| TransportServerStatus | Synchronized |
| TransportConfigStatus | Synchronized |
| AcceptedDomainStatus | Synchronized |
| RemoteDomainStatus | Synchronized |
| SendConnectorStatus | Synchronized |
| MessageClassificationStatus | Synchronized |
| RecipientStatus | Synchronized |

Дополнительно проверить коннекторы: должны присутствовать оба коннектора `EdgeSync`, ручной коннектор на Edge не создается. Порт 50636 должен быть доступен.

Особый случай: TransportServerStatus равен NotSynchronized

Это типичная ситуация, когда ADAM на Edge еще не перечитал учетные данные подписки. Остальные компоненты при этом показывают `Synchronized`, почта работает.

Действия в этом случае:

1. Перезагрузить EDGE.

```powershell
Restart-Computer -Force
```

2. После загрузки запустить службы вручную в указанном порядке, если не запустились.

```powershell
Start-Service MSExchangeEdgeCredential
Start-Sleep -Seconds 15
Start-Service MSExchangeTransport
Start-Sleep -Seconds 10
Start-Service MSExchangeTransportLogSearch
Test-ServiceHealth
```

3. С сервера SANDBOX-MAIL-2 повторить синхронизацию и проверку.

```powershell
Start-EdgeSynchronization
Start-Sleep -Seconds 60
Test-EdgeSynchronization -FullCompareMode
```

Ожидается, что после перезагрузки Edge статус TransportServerStatus станет `Synchronized`.

Если статус остается `NotSynchronized` после перезагрузки, проверить журнал `EdgeSync` на сервере почтовых ящиков.

```powershell
Get-ChildItem "C:\Program Files\Microsoft\Exchange Server\V15\TransportRoles\Logs\EdgeSync" -Recurse -Filter *.log | Sort-Object LastWriteTime -Descending | Select-Object -First 3 | ForEach-Object { $_.FullName; Select-String -Path $_.FullName -Pattern "TransportServer|Error|Failed" | Select-Object -Last 10 }
```

Если в журнале за текущий период ошибок нет, а статус `TransportServerStatus` остается `NotSynchronized` при остальных `Synchronized` компонентах, состояние считается допустимым: локальные параметры транспорта Edge не участвуют в обмене почтой, доставка сообщений работает штатно.

#### 5.1.11. Установка Exchange DKIM Signer

[Exchange DKIM Signer](https://github.com/Pro/dkim-exchange/releases) устанавливается после установки роли Edge Transport и обновления безопасности, до проверки почты.


Установить Exchange DKIM Signer и зарегистрировать транспортный агент поставляемым установщиком.

```powershell
Get-TransportAgent | ft Identity, Enabled, Priority
```

Агент Exchange DkimSigner должен быть Enabled равным True и выполняться последним по приоритету, так как подпись формируется по итоговому виду письма.

```powershell
Set-TransportAgent -Identity "Exchange DkimSigner" -Priority 12
Restart-Service MSExchangeTransport
Get-TransportAgent | ft Identity, Enabled, Priority
```

**Канонизация relaxed/relaxed**

При настройке домена в Exchange DKIM Signer указывается способ канонизации отдельно для заголовков и для тела письма. 
В данном сценарии применяется relaxed для заголовков и relaxed для тела, то есть relaxed/relaxed.

Что означает каждый вариант:

| Режим | Поведение | Последствия |
|---|---|---|
| relaxed для заголовков | имя заголовка приводится к нижнему регистру, лишние пробелы и переносы строк нормализуются | подпись сохраняется, если промежуточный сервер переформатировал заголовки |
| relaxed для тела | нормализуются пробелы в конце строк, пустые строки и переносы | подпись сохраняется при перекодировке и переформатировании тела |
| simple для заголовков | заголовки должны совпадать побайтово | подпись ломается при любом изменении заголовков |
| simple для тела | тело должно совпадать побайтово | подпись ломается при любом изменении тела |

relaxed/relaxed выбрана как наиболее совместимый режим. Через Edge проходят агенты транспорта (антиспам, фильтрация вложений, перезапись адресов), которые могут незначительно менять заголовки и тело. 
При relaxed/relaxed такие изменения не нарушают подпись, поэтому доля успешных проверок DKIM у получателей выше.

Порядок настройки:

1. В конфигурации Exchange DKIM Signer указать для домена cmdlets.ru селектор mail.
2. Для канонизации заголовков задать значение relaxed.
3. Для канонизации тела задать значение relaxed.
4. Указать пути к файлам ключей в каталоге keys и при необходимости список подписываемых заголовков, например from, subject, to, date, message-id.
5. Сохранить конфигурацию и перезапустить транспорт.

```powershell
Restart-Service MSExchangeTransport
Start-Sleep -Seconds 10
Get-Service MSExchangeTransport | ft Name, Status
Get-TransportAgent | ft Identity, Enabled, Priority
```

Далее один из двух сценариев по наличию резервной копии ключей.

- **Сценарий 1.**  
    Импорт ключей из резервной копии. Публичная DNS-запись mail._domainkey.cmdlets.ru не меняется.

```powershell
$keyPath = "C:\Program Files\Exchange DKIM Signer\keys"
New-Item -Path $keyPath -ItemType Directory -Force
Get-ChildItem $keyPath | ft Name, Length, LastWriteTime
Restart-Service MSExchangeTransport
```

В конфигурации Signer указать домен cmdlets.ru, селектор mail, пути к ключам и канонизацию relaxed/relaxed.
Убедиться, что публичная часть импортированного ключа совпадает с TXT-записью в DNS.

- **Сценарий 2.**  
    Установка с нуля, если ключи утрачены. В конфигурации Signer создать домен cmdlets.ru с селектором mail, Signer сгенерирует ключевую пару RSA 2048 бит.
    Скопировать публичный ключ и заменить TXT-запись mail._domainkey.cmdlets.ru в формате v=DKIM1; k=rsa; p=<публичный ключ в Base64>.
    Согласовать изменение с ответственными за DNS и учитывать TTL.

```powershell
Resolve-DnsName mail._domainkey.cmdlets.ru -Type TXT
Restart-Service MSExchangeTransport
```

Пока публичная запись не обновилась, письма подписываются ключом, которого нет в DNS, и проверка DKIM у получателей завершается неудачей.

#### 5.1.12. Проверка работоспособности

```powershell
Get-TransportAgent | ft Identity, Enabled, Priority
Send-MailMessage -To "<внешний-адрес>" -From "<внутренний-адрес>" -Subject "Test outbound" -Body "Test" -Encoding UTF8 -SmtpServer SANDBOX-MAIL-2
Start-Sleep -Seconds 20
Get-MessageTrackingLog -Start (Get-Date).AddMinutes(-3) | ft Timestamp, EventId, Recipients, MessageSubject, RecipientStatus -AutoSize
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
```

Ожидается событие SEND с кодом 250, очередь пуста, письмо доставлено.

Входящая почта: отправить письмо с внешнего адреса на внутренний ящик и проверить доставку.

```powershell
Get-MessageTrackingLog -Start (Get-Date).AddMinutes(-10) -EventId DELIVER | ft Timestamp, EventId, Sender, Recipients, MessageSubject -AutoSize
```

Проверка подписи DKIM.

```powershell
Send-MailMessage -To "check-auth@verifier.port25.com" -From "<внутренний-адрес>" -Subject "DKIM check" -Body "DKIM test" -SmtpServer SANDBOX-MAIL-2
```

Ожидается dkim=pass при проверке в отчете или в заголовках письма. Проверка LDAPS и синхронизации выполняется командами из 5.1.10.

### 5.2. Обновление до CU15 на EDGE

Применяется, если сервер EDGE существует и работает на предыдущем накопительном пакете.
Установка выполняется поверх текущей версии, удаление роли не требуется.
Параметр `/Role` для операции `Upgrade` не указывается.

#### 5.2.1. Обновления Windows

Цель: привести операционную систему к актуальному уровню до установки CU.

1. Открыть центр обновления Windows и установить все доступные обновления.
2. Перезагрузить сервер.
3. Проверить сборку ОС и отсутствие ожидающей перезагрузки.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" | Select-Object ProductName, CurrentBuild, UBR, DisplayVersion
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10 | ft HotFixID, InstalledOn, Description
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired" -ErrorAction SilentlyContinue
```

При наличии значения `PendingFileRenameOperations` перезагрузить сервер и проверить повторно.
Если записи остаются, удалить свойство с бэкапом ветки реестра.

```powershell
reg export "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" C:\Backup-SessionManager.reg /y
Remove-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -Force
```

#### 5.2.2. Проверка состояния перед обновлением

```powershell
Get-ExchangeServer | ft Name, ServerRole, AdminDisplayVersion
Test-ServiceHealth
Get-Service MSExchangeEdgeCredential, MSExchangeTransport, MSExchangeTransportLogSearch, ADAM_MSExchange | ft Name, Status
```

Обновление выполнять только при `RequiredServicesRunning` равном **True** и отсутствии значения `PendingFileRenameOperations`.

Если службы остановлены, запустить их в порядке: **EdgeCredential**, **Transport**, **TransportLogSearch**, затем перезагрузить сервер и проверить повторно.

```powershell
Start-Service MSExchangeEdgeCredential
Start-Sleep -Seconds 15
Start-Service MSExchangeTransport
Start-Sleep -Seconds 10
Start-Service MSExchangeTransportLogSearch
Test-ServiceHealth
```

#### 5.2.3. Установка CU15

Запускать из командной строки, не из PowerShell. Окно консоли должно быть широким, не менее 200 символов.
Установка выполняется с носителя CU15 **ExchangeServer2019-x64-cu15.iso**, смонтированного как диск.

```cmd
mode con: cols=200 lines=50
Setup.exe /mode:Upgrade /IAcceptExchangeServerLicenseTerms_DiagnosticDataOFF
```
Установка занимает от 30 до 60 минут, сопровождается перезапуском служб. По завершении перезагрузить сервер.

> [!IMPORTANT]
> Параметр `/Role` для операции Upgrade недопустим. Для обновления существующего сервера достаточно `/mode:Upgrade`.

#### 5.2.4. Запуск служб

Если службы после обновления не запускаются автоматически.

```powershell
Start-Service MSExchangeEdgeCredential
Start-Sleep -Seconds 15
Start-Service MSExchangeTransport
Start-Sleep -Seconds 10
Start-Service MSExchangeTransportLogSearch
Test-ServiceHealth
```

#### 5.2.5. Установка обновления безопасности SU

ЗОбновление безопасности KB5066367 для Exchange Server 2019 CU15. Описание и файл обновления:

> [Security update for Microsoft Exchange Server 2019 CU15 (KB5066367)](https://support.microsoft.com/en-us/servicing/exchange/server/hotfix/2025/description-of-the-security-update-for-microsoft-exchange-server-2019-cu15-october-14-2025-kb5066367)

Запустить файл от имени администратора: правой кнопкой мыши по **Exchange2019-KB5066367-x64-en.exe**, затем «Запуск от имени администратора». Дождаться завершения установки.

> [!IMPORTANT]
> Официальная рекомендация Microsoft — устанавливать обновление из командной строки с повышенными правами (для пакета .msp указывается полный путь к файлу).
> Установка запуском exe от имени администратора также выполняется с повышенными правами и применяется в данном сценарии. 
> Обязательное условие — повышенные права, иначе обновление может установиться, но сервер не будет защищен.

Затем перезагрузить сервер, даже если перезагрузка не запрошена.

Проверить состояние служб.

```powershell
Test-ServiceHealth
```

Если службы не запущены, то запустить их вручную.

```powershell
Start-Service MSExchangeEdgeCredential
Start-Sleep -Seconds 15
Start-Service MSExchangeTransport
Start-Sleep -Seconds 10
Start-Service MSExchangeTransportLogSearch
Test-ServiceHealth
```

#### 5.2.6. Проверка версии

```powershell
Get-Command ExSetup.exe | ForEach-Object { $_.FileVersionInfo.FileVersion }
Get-ExchangeServer | ft Name, ServerRole, AdminDisplayVersion
Get-Process EdgeTransport -ErrorAction SilentlyContinue | ft Id, StartTime, CPU
```

Ожидается FileVersion вида 15.02.1748.039. Поле AdminDisplayVersion берется из AD и может оставаться 15.2 (Build 1748.10), это нормально.

Известная проблема CU15 для EDGE. Служба EdgeTransport.exe может переставать отвечать и перезапускаться. Описание и временное решение:

> [Edge Transport service stops responding after installing November 2024 SU or Exchange 2019 CU15](https://support.microsoft.com/en-us/servicing/exchange/server/edge-transport-service-stops-responding-after-installing-november-2024-su-or-exchange-2019-cu15)

Признаки проявления: процесс EdgeTransport периодически завершается и запускается заново, в журнале приложения появляются записи о перезапуске службы, возможны задержки в обработке почты.

Проверить процесс и журнал.

```powershell
Get-Process EdgeTransport -ErrorAction SilentlyContinue | ft Id, StartTime, CPU
Get-WinEvent -FilterHashtable @{LogName='Application'; ProviderName='MSExchangeTransport'} -MaxEvents 30 -ErrorAction SilentlyContinue | fl TimeCreated, LevelDisplayName, Message
Get-Service MSExchangeTransport | ft Name, Status, StartType
```

При проявлении проблемы применить временное решение из статьи и предусмотреть установку исправления после его выпуска Microsoft.

#### 5.2.7. Проверка и исправление serialNumber в AD

Значение serialNumber объекта EDGE в AD при обновлении не изменяется автоматически, его задают вручную по образцу сервера почтовых ящиков.

```powershell
$dnEdge = "CN=SANDBOX-EDGE,CN=Servers,CN=Exchange Administrative Group (FYDIBOHF23SPDLT),CN=Administrative Groups,CN=BitOrg,CN=Microsoft Exchange,CN=Services,CN=Configuration,DC=bit,DC=local"
$dnM2 = "CN=SANDBOX-MAIL-2,CN=Servers,CN=Exchange Administrative Group (FYDIBOHF23SPDLT),CN=Administrative Groups,CN=BitOrg,CN=Microsoft Exchange,CN=Services,CN=Configuration,DC=bit,DC=local"
# Бэкап текущего
(Get-ADObject -Identity $dnEdge -Properties serialNumber).serialNumber | Out-File C:\Backup-serialNumber-Edge.txt
# Вписать по эталону MAIL-2
$sn = (Get-ADObject -Identity $dnM2 -Properties serialNumber).serialNumber
Set-ADObject -Identity $dnEdge -Replace @{ serialNumber = "$($sn)" }
# Проверить
Get-ADObject -Identity $dnEdge -Properties serialNumber | fl serialNumber
```

#### 5.2.8. Проверка подписки и синхронизации

```powershell
Get-EdgeSubscription | fl Name, Domain, IsValid
Start-EdgeSynchronization
Start-Sleep -Seconds 60
Test-EdgeSynchronization -FullCompareMode
Get-SendConnector | ft Name, AddressSpaces, SourceTransportServers, Enabled
```

Если `CredentialRecords` равно 0 и в журнале ошибка о неверных учетных данных, подписку пересоздать по 5.1.9, затем перезагрузить Edge и повторить синхронизацию.

Статус `TransportServerStatus` становится `Synchronized` только после перезагрузки Edge. Если в журнале EdgeSync ошибок нет, а статус остается `NotSynchronized`, состояние считается допустимым.

### 5.3. Диагностика типовых проблем этапа EDGE

| Симптом | Причина | Решение |
|---|---|---|
| New-EdgeSubscription FileName: внутри организации нельзя задавать FileName | Edge считает себя частью организации, остаточный объект или ADAM | Удалить подписку на Mailbox, перезапустить ADAM_MSExchange, при неудаче переустановить Edge |
| Start-EdgeSynchronization: Сервер LDAP недоступен | Неверный DNS-суффикс, нет A-записи Edge, недоступен порт 50636, сертификат без SAN | Проверить DNS-суффикс, A-запись Edge, Test-NetConnection на порт 50636, сертификат Edge |
| Служба MSExchangeEdgeCredential циклически падает | Edge не находит свой объект в AD из-за неверного FQDN | Исправить DNS-суффикс и FQDN, перезапустить ADAM, при неудаче переустановить Edge |
| Исходящая почта отклоняется Edge: 550 5.7.54 Unable to relay | Наличие ручного Send-коннектора от Mailbox на Edge | Удалить ручной коннектор, использовать штатную маршрутизацию EdgeSync, перезапустить транспорт |
| Почта не уходит после изменений коннекторов | Транспорт не перечитал конфигурацию | Restart-Service MSExchangeTransport на Mailbox и Edge |
| EdgeSync Failed, CredentialRecords 0 | Подписка рассинхронизирована или Edge не перезагружен | Пересоздать подписку, перезагрузить Edge, запустить службы, синхронизировать |
| TransportServerStatus NotSynchronized | Edge не перезагружен после переподписки | Перезагрузить Edge, запустить службы, синхронизировать |
| serialNumber EDGE в AD не обновляется | Особенность EDGE | Задать вручную по образцу сервера почтовых ящиков |
| DKIM подпись нестабильна | Агент DKIM Signer стоит первым по приоритету | Переставить агент в конец списка приоритетов, перезапустить транспорт |
| Службы не запускаются после установки или обновления | Службы остановлены установщиком или изменен StartType | Запустить вручную в порядке EdgeCredential, Transport, TransportLogSearch, проверить StartType |

### 5.4. Чек-лист этапа EDGE

- [ ] Выбран вариант: установка с нуля (5.1) или обновление существующего сервера (5.2)
- [ ] DNS-суффикс Edge равен bit.local, FQDN SANDBOX-EDGE.bit.local
- [ ] Обновления Windows установлены, перезагрузка выполнена
- [ ] Предусловия проверены: .NET 4.8, Visual C++ 2012 и 2013, ADLDS, свободное место
- [ ] Роль Edge установлена или обновлена до CU15, Test-ServiceHealth без ошибок
- [ ] Установлено обновление безопасности SU, FileVersion равен 15.02.1748.039
- [ ] Службы запущены вручную после установки, обновления и установки SU
- [ ] Сертификат содержит SAN с FQDN, LDAPS на порту 50636 работает
- [ ] Подписка создана и валидна, Domain равен bit.local
- [ ] Test-EdgeSynchronization показывает Normal, все компоненты Synchronized
- [ ] Коннекторы только EdgeSync, ручного коннектора нет
- [ ] serialNumber объекта EDGE в AD соответствует версии организации
- [ ] DKIM Signer установлен, агент Enabled и имеет последний приоритет
- [ ] Исходящая и входящая почта доставляются, DKIM pass

## 6. Этап 3. Проверка почты до восстановления SANDBOX-MAIL-1

### 6.1. Проверка EdgeSync

```powershell
Get-EdgeSubscription | fl Name, Domain, IsValid
Start-EdgeSynchronization
Start-Sleep -Seconds 60
Test-EdgeSynchronization -FullCompareMode
Get-SendConnector | ft Name, AddressSpaces, SourceTransportServers, Enabled
```

Ожидается `SyncStatus` равно `Normal` и все компоненты `Synchronized`.
Статус `TransportServerStatus` становится `Synchronized` только после перезагрузки EDGE.
Если в журнале EdgeSync ошибок нет, а статус остается `NotSynchronized`, состояние считается допустимым.

Если `CredentialRecords` равно 0 и в журнале ошибка о неверных учетных данных, подписку пересоздать.

```powershell
Remove-EdgeSubscription -Identity SANDBOX-EDGE -Confirm:$false
```

На EDGE сформировать файл подписки.

```powershell
New-EdgeSubscription -FileName "C:\EdgeSubscription.xml"
```

Импортировать файл на MAIL-2.

```powershell
New-EdgeSubscription -FileData ([byte[]]$(Get-Content -Path "C:\EdgeSubscription.xml" -Encoding Byte -ReadCount 0)) -Site "Default-First-Site-Name"
```
> [!IMPORTANT]
> Обязательно перезагрузить EDGE, запустить службы, затем выполнить синхронизацию.

### 6.2. Проверка приоритета агента DKIM

Агент подписи DKIM должен выполняться последним, иначе подпись может нарушаться последующими агентами транспорта.

```powershell
Get-TransportAgent | ft Identity, Enabled, Priority
Set-TransportAgent -Identity "Exchange DkimSigner" -Priority 12
Restart-Service MSExchangeTransport
Get-TransportAgent | ft Identity, Enabled, Priority
```

Если командлет недоступен на подписанном EDGE, использовать повторное включение агента, при котором он перемещается в конец списка.

```powershell
Disable-TransportAgent -Identity "Exchange DkimSigner" -Confirm:$false
Enable-TransportAgent -Identity "Exchange DkimSigner"
Restart-Service MSExchangeTransport
```

### 6.3. Тест почты и подписи

```powershell
Send-MailMessage -To "<внешний-адрес>" -From "<внутренний-адрес>" -Subject "Post CU15" -Body "Test" -SmtpServer SANDBOX-MAIL-2
Get-MessageTrackingLog -Start (Get-Date).AddMinutes(-5) | ft Timestamp, EventId, Recipients, MessageSubject, RecipientStatus
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
```

```powershell
Send-MailMessage -To "check-auth@verifier.port25.com" -From "<внутренний-адрес>" -Subject "DKIM check" -Body "DKIM test" -SmtpServer SANDBOX-MAIL-2
```

Ожидается SPF pass и DKIM pass. Результат iprev fail при внешнем адресе провайдера считается допустимым и устраняется настройкой PTR на стороне провайдера.

## 7. Этап 4. Восстановление SANDBOX-MAIL-1 на CU15

### 7.1. Требования к восстанавливаемой машине

Восстановление выполняется на машине с теми же характеристиками, что у утраченного сервера.
Требования основаны на официальном руководстве Microsoft.

Официальные источники:
- [Recover Exchange servers](https://learn.microsoft.com/ru-ru/exchange/high-availability/disaster-recovery/recover-exchange-servers)
- [Recover a database availability group member server](https://learn.microsoft.com/en-us/exchange/high-availability/disaster-recovery/recover-dag-member-servers)

Обязательные параметры:

| Параметр | Требование |
|---|---|
| Имя компьютера | Совпадает с прежним (SANDBOX-SANDBOX-MAIL-1) |
| Домен и сайт AD | Те же, что были (bit.local, Default-First-Site-Name) |
| Версия и редакция ОС | Та же или поддерживаемая (Windows Server 2019 Standard x64) |
| Разрядность | x64 |
| Процессор | Сопоставимый по производительности и количеству ядер |
| Оперативная память | Сопоставимый объем |
| Диски | Сопоставимые по объему и производительности |
| Буквы и назначение томов | Те же, что были (например, D: для баз и логов) |
| Разметка дисков | Соответствует прежней, чтобы пути баз данных совпали с конфигурацией в AD |
| Сетевые параметры | Тот же сайт и подсеть, DNS указывает на внутренний контроллер домена |
| Предусловия Exchange | Установлены (.NET Framework 4.8, Visual C++, роли Windows) |

Учетная запись, под которой выполняется установка, должна входить в Organization Management, иметь права на сброс учетной записи компьютера в AD и быть локальным администратором на восстанавливаемой машине.

Проверить ресурсы и разметку перед установкой.

```powershell
hostname
[System.Net.Dns]::GetHostByName($env:COMPUTERNAME).HostName
Get-CimInstance Win32_ComputerSystem | Select-Object Name, NumberOfProcessors, NumberOfLogicalProcessors, @{n='RAM_GB';e={[math]::Round($_.TotalPhysicalMemory/1GB,1)}}
Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | Select-Object DeviceID, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, @{n='FreeGB';e={[math]::Round($_.FreeSpace/1GB,1)}}
Get-Partition | Select-Object DiskNumber, PartitionNumber, DriveLetter, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}
```

> [!IMPORTANT]
> Почему это принципиально: конфигурация в объекте сервера в AD содержит пути к базам данных, журналам транспорта, поиска и мониторинга.
> Если на новой машине нет тома с теми же буквами и разметкой, восстановленная конфигурация будет ссылаться на несуществующие пути.

### 7.2. Обновления Windows и проверка перезагрузки

Цель: привести операционную систему к актуальному уровню до установки CU. Setup проверяет версии системных файлов и компонентов, при устаревшей ОС возможны ошибки на этапе анализа предусловий.

Порядок:

1. Открыть центр обновления Windows.
2. Установить все доступные обновления.
3. Перезагрузить сервер.

После перезагрузки проверить сборку ОС и отсутствие ожидающей перезагрузки.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" | Select-Object ProductName, CurrentBuild, UBR, DisplayVersion
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10 | ft HotFixID, InstalledOn, Description
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending" -ErrorAction SilentlyContinue
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired" -ErrorAction SilentlyContinue
```

Ожидаемые значения:

| Проверка | Ожидаемое значение |
|---|---|
| ProductName | Windows Server 2019 Standard |
| CurrentBuild | 17763 |
| UBR | актуальное значение, соответствующее последнему установленному обновлению |
| Get-HotFix | последние обновления установлены недавно, список содержит свежие KB |
| PendingFileRenameOperations | значение отсутствует |
| Component Based Servicing RebootPending | значение отсутствует |
| WindowsUpdate RebootRequired | значение отсутствует |

Действия при отклонениях:

- Значение PendingFileRenameOperations присутствует. Перезагрузить сервер и проверить повторно.

```powershell
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
```

- Записи остаются и после перезагрузки. Как правило, это файлы драйверов печати в путях spool\V4Dirs. Удалить свойство с предварительным бэкапом ветки реестра.

```powershell
reg export "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" C:\Backup-SessionManager.reg /y
Remove-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -Force
Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
```

- Список Get-HotFix не содержит свежих обновлений. Повторить поиск обновлений в центре обновления Windows и установить найденные.

Не запускать установку CU при наличии значения PendingFileRenameOperations: Setup остановится с ошибкой об ожидающей перезагрузке.

### 7.3. Проверка имени, FQDN и доверия

```powershell
hostname
[System.Net.Dns]::GetHostByName($env:COMPUTERNAME).HostName
nltest /sc_verify:bit.local
Test-NetConnection sandbox-dc.bit.local -Port 389
```

При ошибке доверия восстановить без вывода из домена.

```powershell
Reset-ComputerMachinePassword -Server sandbox-dc.bit.local -Credential (Get-Credential)
nltest /sc_verify:bit.local
```

Ожидается `NERR_Success`.

### 7.4. Проверка watermark и остатков Search Foundation

Watermark записывается Setup при незавершенной установке роли и блокирует повторный запуск с ошибкой InstallWatermark («во время установки роли ранее произошел сбой»).

Проверить watermark по всем ролям.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\HubTransportRole" -ErrorAction SilentlyContinue | fl Watermark
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\ClientAccessRole" -ErrorAction SilentlyContinue | fl Watermark
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\BridgeheadRole" -ErrorAction SilentlyContinue | fl Watermark
```

Снять найденные watermark. Использовать подготовленный скрипт **C:\Fix-ExchangeRecoverWatermark.ps1**, либо выполнить эквивалентные команды вручную.

```powershell
reg export "HKLM\SOFTWARE\Microsoft\ExchangeServer\V15\HubTransportRole" C:\Backup-HubTransportRole.reg /y
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\HubTransportRole" -Name "Watermark" -Force
reg export "HKLM\SOFTWARE\Microsoft\ExchangeServer\V15\ClientAccessRole" C:\Backup-ClientAccessRole.reg /y
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\ClientAccessRole" -Name "Watermark" -Force
reg export "HKLM\SOFTWARE\Microsoft\ExchangeServer\V15\BridgeheadRole" C:\Backup-BridgeheadRole.reg /y
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\BridgeheadRole" -Name "Watermark" -Force
```

Удаляется только свойство **Watermark**. Свойства `UnpackedVersion` и `Action` сохраняются.

Проверить, что значения сняты.

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\ExchangeServer\V15\HubTransportRole" -ErrorAction SilentlyContinue | fl Watermark, UnpackedVersion, Action
```

> [!IMPORTANT]
> Процедуру снятия watermark повторять после каждой неудачной попытки установки перед следующим запуском Setup.

Папку данных **Search Foundation** удалить с бэкапом.

```powershell
$data = "C:\Program Files\Microsoft\Exchange Server\V15\Bin\Search\Ceres\HostController\Data"
if (Test-Path $data) {
    $backup = "C:\CeresDataBackup-$(Get-Date -Format yyyyMMdd-HHmmss)"
    Copy-Item $data $backup -Recurse -Force
    Remove-Item $data -Recurse -Force
}
Test-Path $data
```

### 7.5. Подготовка объекта сервера в AD

```powershell
$dnM1 = "CN=SANDBOX-SANDBOX-MAIL-1,CN=Servers,CN=Exchange Administrative Group (FYDIBOHF23SPDLT),CN=Administrative Groups,CN=BitOrg,CN=Microsoft Exchange,CN=Services,CN=Configuration,DC=bit,DC=local"
$dnM2 = "CN=SANDBOX-MAIL-2,CN=Servers,CN=Exchange Administrative Group (FYDIBOHF23SPDLT),CN=Administrative Groups,CN=BitOrg,CN=Microsoft Exchange,CN=Services,CN=Configuration,DC=bit,DC=local"
# Бэкап текущего
(Get-ADObject -Identity $dnM1 -Properties serialNumber).serialNumber | Out-File C:\Backup-serialNumber-SANDBOX-MAIL-1.txt
# Вписать по эталону MAIL-2
$sn = (Get-ADObject -Identity $dnM2 -Properties serialNumber).serialNumber
Set-ADObject -Identity $dnM1 -Replace @{ serialNumber = "$($sn)" }
# Проверить
Get-ADObject -Identity $dnM1 -Properties serialNumber, msExchCurrentServerRoles, msExchInstallWatermark | fl Name, serialNumber, msExchCurrentServerRoles, msExchInstallWatermark
```

Значение `serialNumber` берется с обновленного MAIL-2. Атрибут `msExchInstallWatermark` должен отсутствовать или быть пустым.

### 7.6. Повторная проверка DAG

Перед восстановлением убедиться, что SANDBOX-MAIL-1 не числится в DAG и копий баз на нем нет.
Если после отката снапшота контроллера домена состояние вернулось, повторить процедуру из раздела 3.

```powershell
Get-DatabaseAvailabilityGroup DAG01 | fl Name, Servers
Get-ClusterNode | ft Name, State
Get-MailboxDatabase -Status | ft Name, Servers
```

### 7.7. Снять подписку EDGE перед восстановлением

Где выполнять: на MAIL-2, в Exchange Management Shell.

Это обязательный шаг. При наличии подписки EDGE установка на SANDBOX-MAIL-1 завершается ошибкой о внутреннем сертификате транспорта: Setup исправляет сертификат в AD, но выбрасывает исключение, так как Edge после этого требует переподписки. Пока подписка существует, ошибка повторяется на каждой попытке.

Проверить и снять подписку.

```powershell
Get-EdgeSubscription | fl Name, Domain
Remove-EdgeSubscription -Identity SANDBOX-EDGE -Confirm:$false
Get-EdgeSubscription
```

Ожидается, что список подписок пуст.

Учесть последствия на время восстановления:

- служба EdgeSync на серверах почтовых ящиков перестает синхронизировать конфигурацию;
- коннекторы EdgeSync удаляются;
- внешняя почта через Edge продолжает идти, так как Edge уже получил конфигурацию ранее;
- после восстановления SANDBOX-MAIL-1 подписка создается заново по разделу 8.1.

### 7.8. Запуск восстановления 

Запускать из командной строки. Параметр `/RecoverServer` для восстановления.
Установка выполняется с носителя CU15 **ExchangeServer2019-x64-cu15.iso**, смонтированного как диск.

```cmd
mode con: cols=200 lines=50
Setup.exe /m:RecoverServer /IAcceptExchangeServerLicenseTerms_DiagnosticDataOFF
```

Носитель CU15. Ключи `/DoNotEnableEP` не требуются.

### 7.9. Проверка после установки

Где выполнять: на SANDBOX-MAIL-1.

Перезагрузить сервер после завершения установки, затем выполнить проверки.

```powershell
Get-ExchangeServer | ft Name, ServerRole, AdminDisplayVersion
Get-Command ExSetup.exe | ForEach-Object { $_.FileVersionInfo.FileVersion }
Test-ServiceHealth
Get-MailboxServer | ft Name
Get-MailboxDatabase | ft Name, MountedOnServer, Mounted
Get-Service MSExchangeIS, MSExchangeRPC, MSExchangeTransport, MSExchangeRepl | ft Name, Status
```

Ожидаемые значения после восстановления на CU15 до установки SU:

| Проверка | Ожидаемое значение |
|---|---|
| AdminDisplayVersion | 15.2 (Build 1748.10) |
| FileVersion | 15.02.1748.010 |
| Get-MailboxServer | в списке присутствует SANDBOX-SANDBOX-MAIL-1 |
| Get-MailboxDatabase | базы смонтированы на MAIL-2 |
| MSExchangeIS, MSExchangeRPC, MSExchangeTransport, MSExchangeRepl | Running |

Отсутствие копий баз на SANDBOX-MAIL-1 на этом этапе ожидаемо: копии удалены перед восстановлением и добавляются заново в разделе 8.4. Базы обслуживаются MAIL-2.

Особенность на этом этапе: в `Test-ServiceHealth` роль транспортного сервера-концентратора может показывать `RequiredServicesRunning` равное `False` из-за остановленной службы **MSExchangeEdgeSync**.
Это ожидаемо, так как подписка EDGE снята перед восстановлением. Служба запустится после переподписки EDGE в разделе 8.1. Остальные роли должны показывать True.

Действия при отклонениях:

- Службы не запущены или `RequiredServicesRunning` равно `False` по другим причинам. Запустить службы вручную по разделу 7.11 и проверить повторно.

```powershell
Test-ServiceHealth
Get-Service MSExchangeIS, MSExchangeRPC, MSExchangeServiceHost, MSExchangeDelivery, MSExchangeSubmission, MSExchangeThrottling, MSExchangeMailboxReplication, MSExchangeTransport | ft Name, Status, StartType
```

- Версия не соответствует ожидаемой. Проверить завершение установки по журналу.

```powershell
Get-Content C:\ExchangeSetupLogs\ExchangeSetup.log -Tail 60
```

- Базы данных не смонтированы на MAIL-2. Проверить состояние копий на MAIL-2 и при необходимости смонтировать.

```powershell
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status
Mount-Database -Identity DB_HDD_1 -ErrorAction SilentlyContinue
Mount-Database -Identity DB_HDD_2 -ErrorAction SilentlyContinue
```

> [!IMPORTANT]
> Переходить к установке SU (раздел 7.10) только после успешного прохождения всех проверок.

### 7.10. Установка SU

Обновление безопасности KB5066367 для Exchange Server 2019 CU15. Описание и файл обновления:

> [Security update for Microsoft Exchange Server 2019 CU15 (KB5066367)](https://support.microsoft.com/en-us/servicing/exchange/server/hotfix/2025/description-of-the-security-update-for-microsoft-exchange-server-2019-cu15-october-14-2025-kb5066367)

Запустить файл от имени администратора: правой кнопкой мыши по **Exchange2019-KB5066367-x64-en.exe**, затем «Запуск от имени администратора». Дождаться завершения установки.

> [!IMPORTANT]
> Официальная рекомендация Microsoft — устанавливать обновление из командной строки с повышенными правами (для пакета .msp указывается полный путь к файлу).
> Установка запуском exe от имени администратора также выполняется с повышенными правами и применяется в данном сценарии. 
> Обязательное условие — повышенные права, иначе обновление может установиться, но сервер не будет защищен.

Затем перезагрузить сервер, даже если перезагрузка не запрошена.

Проверить версию файлов и состояние служб.

```powershell
Get-Command ExSetup.exe | ForEach-Object { $_.FileVersionInfo.FileVersion }
Test-ServiceHealth
```

> [!NOTE]
> Ожидается FileVersion вида 15.02.1748.039.

### 7.11. Запуск служб после установки

Где выполнять: на SANDBOX-MAIL-1.

После установки CU или SU службы Exchange могут оставаться остановленными, а тип запуска — измененным. 
Это штатное поведение установщика. Службы запускаются вручную в строгом порядке, так как часть из них зависит от других:
- без службы `ServiceHost` не поднимаются остальные, без `Information Store` не работают `RPC`, `Delivery` и `Submission`.

#### 7.11.1. Зафиксировать текущее состояние

```powershell
Get-Service MSExchangeIS, MSExchangeRPC, MSExchangeServiceHost, MSExchangeDelivery, MSExchangeSubmission, MSExchangeThrottling, MSExchangeMailboxReplication, MSExchangeTransport, MSExchangeTransportLogSearch, MSExchangeEdgeSync | ft Name, Status, StartType
```

Ожидается, что часть служб находится в состоянии `Stopped`, а тип запуска может быть `Manual` или `Disabled`.

#### 7.11.2. Установить автоматический тип запуска

```powershell
'MSExchangeADTopology','MSExchangeServiceHost','MSExchangeIS','MSExchangeRPC','MSExchangeDelivery','MSExchangeSubmission','MSExchangeThrottling','MSExchangeMailboxReplication','MSExchangeTransport','MSExchangeTransportLogSearch','MSExchangeRepl','MSExchangeMailboxAssistants' | ForEach-Object { Set-Service -Name $_ -StartupType Automatic -ErrorAction SilentlyContinue }
```

Команда не выдает ошибок для отсутствующих служб. После выполнения проверить тип запуска.

```powershell
Get-Service MSExchangeADTopology, MSExchangeServiceHost, MSExchangeIS, MSExchangeRPC, MSExchangeTransport | ft Name, Status, StartType
```

> [!NOTE]
> Ожидается `Automatic` для всех перечисленных служб.

#### 7.11.3. Запустить службы в требуемом порядке

Порядок запуска определяется зависимостями. Служба ServiceHost отдает конфигурацию остальным службам, без нее не инициализируются Information Store и транспорт. Служба Information Store является основой для RPC, Replication, Assistants, Submission, Delivery, Throttling и MailboxReplication. Транспорт нужен для TransportLogSearch, Submission, Delivery и EdgeSync. Службы IIS обеспечивают клиентский доступ.

Порядок запуска:

| № | Служба | Назначение | Зависит от |
|---|---|---|---|
| 1 | IISAdmin | управление IIS | — |
| 2 | W3SVC | веб-публикация: OWA, ECP, EWS, MAPI | IISAdmin |
| 3 | WinRM | удаленное управление, Exchange PowerShell | — |
| 4 | MSExchangeADTopology | доступ к топологии и конфигурации AD | WinRM, AD |
| 5 | MSExchangeServiceHost | хост служб Exchange, отдает конфигурацию остальным | ADTopology |
| 6 | MSExchangeIS | хранилище почтовых ящиков | ADTopology, ServiceHost |
| 7 | MSExchangeRPC | RPC-доступ клиентов к хранилищу | IS |
| 8 | MSExchangeRepl | репликация, Active Manager | IS |
| 9 | MSExchangeMailboxAssistants | помощники почтовых ящиков | IS |
| 10 | MSExchangeTransport | транспорт Hub | ADTopology, ServiceHost |
| 11 | MSExchangeFrontEndTransport | фронтенд-транспорт, если присутствует | ADTopology, ServiceHost |
| 12 | MSExchangeTransportLogSearch | поиск по журналам транспорта | Transport |
| 13 | MSExchangeSubmission | прием сообщений от хранилища | IS, Transport |
| 14 | MSExchangeDelivery | доставка в хранилище | IS, Transport |
| 15 | MSExchangeThrottling | ограничение нагрузки | IS |
| 16 | MSExchangeMailboxReplication | перемещение ящиков, MRS | IS, RPC |

Запустить службы в указанном порядке. Скрипт пропускает уже работающие службы и отсутствующие компоненты, выводит результат по каждой службе.

```powershell
$order = @(
    'IISAdmin',
    'W3SVC',
    'WinRM',
    'MSExchangeADTopology',
    'MSExchangeServiceHost',
    'MSExchangeIS',
    'MSExchangeRPC',
    'MSExchangeRepl',
    'MSExchangeMailboxAssistants',
    'MSExchangeTransport',
    'MSExchangeFrontEndTransport',
    'MSExchangeTransportLogSearch',
    'MSExchangeSubmission',
    'MSExchangeDelivery',
    'MSExchangeThrottling',
    'MSExchangeMailboxReplication'
)

foreach ($name in $order) {
    $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $svc) {
        Write-Host ("SKIP  {0}" -f $name) -ForegroundColor DarkGray
        continue
    }
    if ($svc.Status -eq 'Running') {
        Write-Host ("OK    {0}" -f $name) -ForegroundColor Green
        continue
    }
    try {
        Start-Service -Name $name -ErrorAction Stop
        Start-Sleep -Seconds 5
        $state = (Get-Service -Name $name).Status
        Write-Host ("START {0} -> {1}" -f $name, $state) -ForegroundColor Yellow
    }
    catch {
        Write-Host ("FAIL  {0} : {1}" -f $name, $_.Exception.Message) -ForegroundColor Red
    }
}
```

Проверить состояние всех служб и тест состояния ролей.

```powershell
Get-Service IISAdmin, W3SVC, WinRM, MSExchangeADTopology, MSExchangeServiceHost, MSExchangeIS, MSExchangeRPC, MSExchangeRepl, MSExchangeMailboxAssistants, MSExchangeTransport, MSExchangeTransportLogSearch, MSExchangeSubmission, MSExchangeDelivery, MSExchangeThrottling, MSExchangeMailboxReplication | ft Name, Status
Test-ServiceHealth
```

Ожидается, что службы находятся в состоянии Running, роль сервера почтовых ящиков и роль клиентского доступа показывают RequiredServicesRunning равное True.

Служба MSExchangeEdgeSync запускается отдельно, так как зависит от наличия подписки EDGE.

```powershell
Start-Service MSExchangeEdgeSync -ErrorAction SilentlyContinue
Get-Service MSExchangeEdgeSync | ft Name, Status, StartType
Test-ServiceHealth
```

> [!NOTE]
> Служба `MSExchangeEdgeSync` не запустится, пока подписка EDGE не создана. Это ожидаемо: служба поднимется после переподписки EDGE в разделе 8.1. Остальные службы должны быть в состоянии `Running`.

#### 7.11.4. Действия, если служба не запускается

PowerShell-командлет Start-Service не показывает причину отказа. Для получения текста ошибки использовать net start из командной строки.

```powershell
net start MSExchangeIS
net start MSExchangeTransport
```

Проверить журнал приложения.

```powershell
Get-EventLog -LogName Application -Newest 40 | Where-Object { $_.EntryType -eq "Error" } | fl TimeGenerated, Source, Message
```

Типичные причины:

| Служба | Возможная причина | Решение |
|---|---|---|
| MSExchangeServiceHost | Не найден объект сервера в AD, неверный FQDN или DNS-суффикс | Проверить hostname, FQDN, DNS-суффикс и доверие к контроллеру домена |
| MSExchangeIS | Проблема с базой данных или правами на каталоги | Проверить журнал, состояние баз, права на пути баз и логов |
| MSExchangeTransport | Ошибка конфигурации транспорта, занят порт 25 | Проверить журнал, коннекторы, занятость портов |
| MSExchangeEdgeSync | Отсутствует подписка EDGE | Ожидаемо, запустится после переподписки |

Проверить FQDN и доверие.

```powershell
hostname
[System.Net.Dns]::GetHostByName($env:COMPUTERNAME).HostName
nltest /sc_verify:bit.local
```

При необходимости перезагрузить сервер и повторить запуск служб.

```powershell
Restart-Computer -Force
```

> [!IMPORTANT]
> Переходить к проверке Extended Protection (раздел 7.12) только при запущенных службах ролей почтовых ящиков и клиентского доступа.

### 7.12. Проверка Extended Protection

Значения должны совпадать с MAIL-2.

```powershell
Get-OWAVirtualDirectory -Server SANDBOX-SANDBOX-MAIL-1 | ft Name, ExtendedProtectionTokenChecking
Get-ECPVirtualDirectory -Server SANDBOX-SANDBOX-MAIL-1 | ft Name, ExtendedProtectionTokenChecking
Get-MapiVirtualDirectory -Server SANDBOX-SANDBOX-MAIL-1 | ft Name, ExtendedProtectionTokenChecking
Get-WebServicesVirtualDirectory -Server SANDBOX-SANDBOX-MAIL-1 | ft Name, ExtendedProtectionTokenChecking
Get-OABVirtualDirectory -Server SANDBOX-SANDBOX-MAIL-1 | ft Name, ExtendedProtectionTokenChecking
Get-ActiveSyncVirtualDirectory -Server SANDBOX-SANDBOX-MAIL-1 | ft Name, ExtendedProtectionTokenChecking
Get-PowerShellVirtualDirectory -Server SANDBOX-SANDBOX-MAIL-1 | ft Name, ExtendedProtectionTokenChecking
```

## 8. Этап 5. Переподписка EDGE, DAG, копии и распределение активных баз

Перед операциями с DAG и копиями баз определить сервер `PrimaryActiveManager` и выполнять команды на нем.

```powershell
Get-DatabaseAvailabilityGroup DAG01 -Status | fl Name, Servers, OperationalServers, PrimaryActiveManager
```

> [!IMPORTANT]
> Без ключа `-Status` поля `OperationalServers` и `PrimaryActiveManager` не заполняются, так как командлет возвращает только конфигурацию из AD. Отсутствие значений без `-Status` не является признаком неисправности.

### 8.1. Переподписка EDGE

На EDGE сформировать файл подписки.

```powershell
New-EdgeSubscription -FileName "C:\EdgeSubscription.xml"
```

Перенести файл на MAIL-2 и импортировать подписку.

```powershell
New-EdgeSubscription -FileData ([byte[]]$(Get-Content -Path "C:\EdgeSubscription.xml" -Encoding Byte -ReadCount 0)) -Site "Default-First-Site-Name"
Get-EdgeSubscription | fl Name, Domain, IsValid
```

Перезагрузить EDGE, после загрузки запустить службы вручную.

```powershell
Start-Service MSExchangeEdgeCredential
Start-Sleep -Seconds 15
Start-Service MSExchangeTransport
Start-Sleep -Seconds 10
Start-Service MSExchangeTransportLogSearch
Test-ServiceHealth
```

Запустить EdgeSync и выполнить синхронизацию.

```powershell
Start-Service MSExchangeEdgeSync
Start-EdgeSynchronization
Start-Sleep -Seconds 60
Test-EdgeSynchronization -FullCompareMode
Get-SendConnector | ft Name, AddressSpaces, SourceTransportServers, Enabled
```

### 8.2. Ввод SANDBOX-MAIL-1 в DAG

```powershell
Add-DatabaseAvailabilityGroupServer -Identity DAG01 -MailboxServer SANDBOX-SANDBOX-MAIL-1
Get-ClusterNode | ft Name, State
Get-DatabaseAvailabilityGroup DAG01 -Status | fl Servers, OperationalServers, PrimaryActiveManager
```

> [!NOTE]
> Предупреждения о необходимости перезапуска службы банка данных являются информационными и не требуют немедленных действий.

### 8.3. Проверка состояния DAG

```powershell
Get-DatabaseAvailabilityGroup DAG01 -Status | fl Name, Servers, OperationalServers, PrimaryActiveManager
Test-ReplicationHealth
```

Test-ReplicationHealth выполняется отдельно на каждом сервере DAG. Ожидается, что все проверки пройдены, включая ClusterService, ReplayService, ActiveManager, QuorumGroup, FileShareQuorum, DatabaseRedundancy, DatabaseAvailability, DBCopySuspended, DBCopyFailed, DBLogCopyKeepingUp, DBLogReplayKeepingUp.

> [!IMPORTANT]
> Если какая-либо проверка не пройдена, анализировать именно ее результат, а не значения пустых полей командлета.

### 8.4. Добавление копий баз данных

> [!IMPORTANT]
> Добавлять копию по одной за раз, не одновременно.

Сначала DB_HDD_1 до завершения.

```powershell
Add-MailboxDatabaseCopy -Identity DB_HDD_1 -MailboxServer SANDBOX-SANDBOX-MAIL-1
```
Мониторинг копирования DB_HDD_1.

```powershell
while ($true) {
    $x = Get-MailboxDatabaseCopyStatus -Identity 'DB_HDD_1\SANDBOX-SANDBOX-MAIL-1'
    '{0:HH:mm:ss}  {1,-16} copy={2,4}  replay={3,3}  last={4:HH:mm:ss}  write={5:N0}ms' -f `
        (Get-Date), $x.Status, $x.CopyQueueLength, $x.ReplayQueueLength, `
        $x.LastCopiedLogTime, $x.RecentDiskWriteLatencyMs
    Start-Sleep -Seconds 10
}
```

Когда статус стантет Healthy, выполнить DB_HDD_2.
```powershell
Add-MailboxDatabaseCopy -Identity DB_HDD_2 -MailboxServer SANDBOX-SANDBOX-MAIL-1
```

Мониторинг копирования DB_HDD_2.

```powershell
while ($true) {
    $x = Get-MailboxDatabaseCopyStatus -Identity 'DB_HDD_2\SANDBOX-SANDBOX-MAIL-1'
    '{0:HH:mm:ss}  {1,-16} copy={2,4}  replay={3,3}  last={4:HH:mm:ss}  write={5:N0}ms' -f `
        (Get-Date), $x.Status, $x.CopyQueueLength, $x.ReplayQueueLength, `
        $x.LastCopiedLogTime, $x.RecentDiskWriteLatencyMs
    Start-Sleep -Seconds 10
}
```

Не перезапускать службу **MSExchangeIS** во время копирования, это приводит к статусу `DisconnectedAndResynchronizing` и откату процесса.
Признак завершения: статус `Healthy` и обе очереди равны нулю.

Если копия не продвигается более десяти минут, пересоздать ее с полным посевом.

Сначала DB_HDD_1 до завершения засева.
```powershell
Update-MailboxDatabaseCopy -Identity "DB_HDD_1\SANDBOX-SANDBOX-MAIL-1" -DeleteExistingFiles -Confirm:$false
```

После DB_HDD_2.
```powershell
Update-MailboxDatabaseCopy -Identity "DB_HDD_2\SANDBOX-SANDBOX-MAIL-1" -DeleteExistingFiles -Confirm:$false
```

### 8.5. Импорт и назначение сертификатов

```powershell
Import-ExchangeCertificate -FileData ([byte[]]$(Get-Content -Path "C:\DISTRIB\Exchange\cmdlets.ru.pfx" -Encoding Byte -ReadCount 0)) -Password (Read-Host -AsSecureString)
Get-ExchangeCertificate | ft Thumbprint, Subject, Services, NotAfter
Enable-ExchangeCertificate -Thumbprint <thumbprint> -Services IMAP, POP, IIS, SMTP
```

При запросе подтверждения о перезаписи сертификата SMTP по умолчанию ответить утвердительно.

### 8.6. Распределение активных баз данных между серверами

Цель: активная копия DB_HDD_1 на SANDBOX-MAIL-1, активная копия DB_HDD_2 на MAIL-2. Нагрузка распределяется, у каждой базы остается пассивная копия на втором сервере.

> [!IMPORTANT]
> Изменение предпочтения активации, выполненное не на сервере `PrimaryActiveManager`, может не отразиться из-за кэша **AD**.
> В этом случае повторить команду на сервере `PrimaryActiveManager` или прочитать значение с явным указанием контроллера домена.

Зафиксировать текущее состояние.

```powershell
Get-MailboxDatabase -Status | ft Name, MountedOnServer, Mounted, ActivationPreference
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status, ActiveDatabaseCopy -AutoSize
```

Задать предпочтение активации для DB_HDD_1.

```powershell
Set-MailboxDatabaseCopy -Identity "DB_HDD_1\SANDBOX-SANDBOX-MAIL-1" -ActivationPreference 1
Get-MailboxDatabase DB_HDD_1 -Status | ft Name, ActivationPreference
```

Ожидается, что для DB_HDD_1 приоритет SANDBOX-MAIL-1 равен 1, MAIL-2 равен 2. Для DB_HDD_2 приоритеты остаются MAIL-2 равен 1, SANDBOX-MAIL-1 равен 2.

```powershell
Get-MailboxDatabase DB_HDD_1 -Status -DomainController sandbox-dc.bit.local | ft Name, ActivationPreference
```
> [!NOTE]
> Предпочтение активации определяет, на каком сервере база будет активирована после перезагрузки или автоматического переключения, поэтому предпочтение задается до перемещения активной копии.

Переместить активную копию базы.

```powershell
Move-ActiveMailboxDatabase DB_HDD_1 -ActivateOnServer SANDBOX-SANDBOX-MAIL-1 -Confirm:$false
```

Если активация не выполняется из-за проверки монтирования, указать политику явно.

```powershell
Move-ActiveMailboxDatabase DB_HDD_1 -ActivateOnServer SANDBOX-SANDBOX-MAIL-1 -MountDialOverride BestEffort -Confirm:$false
```

Проверить результат.

```powershell
Get-MailboxDatabase -Status | ft Name, MountedOnServer, Mounted, ActivationPreference
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status, ActiveDatabaseCopy -AutoSize
```

> [!NOTE]
> Ожидается: DB_HDD_1 смонтирована на SANDBOX-MAIL-1 и активная копия SANDBOX-SANDBOX-MAIL-1, DB_HDD_2 смонтирована на MAIL-2 и активная копия SANDBOX-MAIL-2.
> Пассивные копии на втором сервере имеют статус `Healthy`.
> редпочтение активации определяет, на каком сервере база будет активирована после перезагрузки или автоматического переключения, поэтому предпочтение задается до перемещения активной копии.

### 8.7. Финальная проверка

```powershell
Test-ReplicationHealth
Get-DatabaseAvailabilityGroup DAG01 -Status | fl Servers, OperationalServers, PrimaryActiveManager
Get-MailboxDatabase -Status | ft Name, MountedOnServer, Mounted
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status, ActiveDatabaseCopy, CopyQueueLength, ReplayQueueLength
Get-Queue | ft Identity, NextHopDomain, Status, MessageCount, LastError -AutoSize
```

Test-ReplicationHealth выполнить на каждом сервере DAG. Ожидается, что все проверки пройдены, `OperationalServers` содержит оба сервера, `PrimaryActiveManager` заполнен.

Проверить отправку и получение почты.

```powershell
$Body = "Кейс успешно завершен."
Send-MailMessage -To "<внешний-адрес>" -From "<внутренний-адрес>" -Subject "[EXCHANGE] Recover is done" -Body $Body -Encoding UTF8 -SmtpServer SANDBOX-SANDBOX-MAIL-1
Get-MessageTrackingLog -Start (Get-Date).AddMinutes(-5) | ft Timestamp, EventId, Recipients, MessageSubject, RecipientStatus
```

Примечание: для сообщений с не-ASCII символами в теле указывать параметр `-Encoding UTF8`, иначе кириллица передается как знаки вопроса.
Это особенность командлета Send-MailMessage, а не Exchange.

Проверка подписи DKIM.

```powershell
Send-MailMessage -To "check-auth@verifier.port25.com" -From "<внутренний-адрес>" -Subject "DKIM check" -Body "DKIM test" -SmtpServer SANDBOX-SANDBOX-MAIL-1
```

Ожидается SPF pass и DKIM pass.

## 9. Итоговое ожидаемое состояние

```powershell
Get-MailboxDatabase -Status | ft Name, MountedOnServer, Mounted, ActivationPreference
Get-DatabaseAvailabilityGroup DAG01 -Status | fl Servers, OperationalServers, PrimaryActiveManager
Get-MailboxDatabaseCopyStatus | ft DatabaseName, Name, Status, ActiveDatabaseCopy
```

> [!NOTE]
> Ожидаемое состояние: DB_HDD_1 активна на SANDBOX-MAIL-1, DB_HDD_2 активна на MAIL-2, у каждой базы есть здоровая пассивная копия на втором сервере.
> Оба сервера входят в `OperationalServers`, `PrimaryActiveManager` заполнен, все проверки Test-ReplicationHealth пройдены на обоих серверах, почта ходит в обе стороны, DKIM pass.

## 10. Типовые ошибки и решения

| Ошибка | Причина | Решение |
|---|---|---|
| Ошибка привязки ExtendedProtectionTokenChecking, значение NULL | Дефект CU14 при RecoverServer | Путь A: носитель CU13 и upgrade. Путь B: обновление организации до CU15 |
| RebootPending | Ожидается перезагрузка после предыдущей установки или обновлений ОС | Перезагрузить, при залипании записей о драйверах печати удалить свойство с бэкапом |
| MemberOfDatabaseAvailabilityGroup | Сервер числится членом DAG | Удалить копии баз, затем Remove-DatabaseAvailabilityGroupServer с ConfigurationOnly |
| InstallWatermark | Незавершенная установка роли | Снять свойство Watermark у соответствующей роли с бэкапом ветки реестра |
| Old nodes belonging to the system Fsis | Остатки данных Search Foundation | Удалить папку HostController\Data с бэкапом |
| ContentSubmitters отсутствует | Нет роли в организации при переустановке Search Foundation | Удалить строку AuthorizedRole ContentSubmitters из четырех файлов WcfConfigurator.xml |
| Внутренний сертификат транспорта поврежден | Невалидный msExchServerInternalTLSCert при наличии подписки EDGE | Снять подписку EDGE, выполнить RecoverServer, затем переподписать EDGE |
| Console.SetCursorPosition | Узкое окно консоли | Запускать из cmd с шириной не менее 200 символов |
| ProcessNeedsToBeClosedOnUpgrade | Открытые файлы Exchange (taskhostw, PowerShell) | Закрыть PowerShell и ISE, запускать Setup из командной строки |
| Параметр roles недопустим для операции Upgrade | Ключ /Role указан при /mode:Upgrade | Убрать /Role, достаточно /mode:Upgrade |
| Службы не запускаются после CU или SU | StartType изменен или службы остановлены установщиком | Проверить StartType, запустить вручную в правильном порядке |
| EdgeSync Failed, CredentialRecords 0 | Подписка рассинхронизирована или EDGE не перезагружен | Пересоздать подписку, перезагрузить EDGE, запустить службы, синхронизировать |
| TransportServerStatus NotSynchronized | EDGE не перезагружен после переподписки | Перезагрузить EDGE, запустить службы, синхронизировать |
| serialNumber EDGE в AD не обновляется | Особенность EDGE | Задать вручную по образцу сервера почтовых ящиков |
| DKIM подпись нестабильна | Агент DKIM Signer стоит первым по приоритету | Переставить агент в конец списка приоритетов, перезапустить транспорт |
| OperationalServers и PrimaryActiveManager пусты | Командлет выполнен без ключа -Status | Проверять состояние через Get-DatabaseAvailabilityGroup -Status, здоровье через Test-ReplicationHealth |
| Предпочтение активации не меняется | Команда выполнена не на сервере PrimaryActiveManager, кэш AD | Повторить на сервере PrimaryActiveManager или указать контроллер домена явно |
| Членство в DAG и копии вернулись после отката снапшота | Откат контроллера домена восстановил состояние AD | Повторно удалить копии баз и вывести сервер из DAG |
| Кириллица в письме отображается знаками вопроса | Не указан параметр -Encoding в Send-MailMessage | Указывать -Encoding UTF8 при отправке тестовых сообщений |

## 11. Чек-лист восстановления

- [ ] Определен путь восстановления (CU13 или CU15)
- [ ] DAG подготовлен: SANDBOX-MAIL-1 выведен, копии баз удалены, узел удален из кластера
- [ ] MAIL-2 обновлен до CU15, SU установлен, версия файлов совпадает
- [ ] EDGE обновлен до CU15, SU установлен, serialNumber в AD исправлен
- [ ] EdgeSync синхронизирован, почта и подпись DKIM проверены
- [ ] SANDBOX-MAIL-1: характеристики машины соответствуют прежним (имя, ОС, CPU, RAM, диски, буквы томов)
- [ ] SANDBOX-MAIL-1: Windows Update, предусловия, доверие к домену в порядке
- [ ] SANDBOX-MAIL-1: watermark отсутствует, RebootPending отсутствует, данные Search Foundation очищены
- [ ] SANDBOX-MAIL-1: serialNumber в AD соответствует уровню организации
- [ ] SANDBOX-MAIL-1: повторно проверено отсутствие в DAG и копий баз
- [ ] Подписка EDGE снята перед RecoverServer
- [ ] RecoverServer выполнен с носителя CU15
- [ ] SU установлен на SANDBOX-MAIL-1, службы запущены, Extended Protection совпадает
- [ ] EDGE переподписан, перезагружен, EdgeSync синхронизирован
- [ ] SANDBOX-MAIL-1 введен в DAG, оба узла Up
- [ ] Копии баз на SANDBOX-MAIL-1 Healthy
- [ ] PrimaryActiveManager определен через -Status, Test-ReplicationHealth пройден на обоих серверах
- [ ] Сертификаты импортированы и назначены для IMAP, POP, IIS, SMTP
- [ ] Предпочтение активации задано: DB_HDD_1 первым SANDBOX-MAIL-1, DB_HDD_2 первым MAIL-2
- [ ] Активные копии распределены: DB_HDD_1 на SANDBOX-MAIL-1, DB_HDD_2 на MAIL-2
- [ ] Пассивные копии на втором сервере в статусе Healthy
- [ ] Почта отправляется и принимается, DKIM pass

<p align="right"><a href="#readme-top">🔝</a></p>
