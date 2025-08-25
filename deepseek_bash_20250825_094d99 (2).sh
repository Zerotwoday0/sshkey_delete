#!/bin/bash

# Скрипт для настройки SSH: отключает вход по ключу, включает вход по паролю
# Использование: sudo ./configure_ssh.sh

set -e  # Завершить скрипт при любой ошибке

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Функция для вывода цветных сообщений
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Проверка прав root
check_root() {
    if [ "$EUID" -ne 0 ]; then
        print_error "Этот скрипт должен запускаться с правами root"
        exit 1
    fi
}

# Резервное копирование конфигурации SSH
backup_ssh_config() {
    local backup_file="/etc/ssh/sshd_config.backup.$(date +%Y%m%d_%H%M%S)"
    cp /etc/ssh/sshd_config "$backup_file"
    print_status "Создана резервная копия: $backup_file"
}

# Настройка SSH для входа по паролю
configure_ssh_password() {
    print_status "Настраиваю SSH для входа по паролю..."
    
    # Отключаем аутентификацию по ключу
    sed -i 's/^#*PubkeyAuthentication.*/PubkeyAuthentication no/' /etc/ssh/sshd_config
    sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
    sed -i 's/^#*PermitEmptyPasswords.*/PermitEmptyPasswords no/' /etc/ssh/sshd_config
    sed -i 's/^#*PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
    
    # Убедимся, что нет дублирующих параметров
    grep -q "^PubkeyAuthentication" /etc/ssh/sshd_config || echo "PubkeyAuthentication no" >> /etc/ssh/sshd_config
    grep -q "^PasswordAuthentication" /etc/ssh/sshd_config || echo "PasswordAuthentication yes" >> /etc/ssh/sshd_config
    
    print_status "Конфигурация SSH обновлена"
}

# Создание сильного пароля для пользователя
set_user_password() {
    local username=$1
    if [ -z "$username" ]; then
        read -p "Введите имя пользователя: " username
    fi
    
    if id "$username" &>/dev/null; then
        print_status "Устанавливаю пароль для пользователя $username"
        passwd "$username"
    else
        print_error "Пользователь $username не существует"
        exit 1
    fi
}

# Перезагрузка SSH службы
restart_ssh() {
    print_status "Перезапускаю SSH службу..."
    
    if command -v systemctl &> /dev/null; then
        systemctl restart ssh
        systemctl status ssh --no-pager -l
    elif command -v service &> /dev/null; then
        service ssh restart
    else
        print_error "Не удалось определить способ перезагрузки SSH"
        exit 1
    fi
    
    print_status "SSH служба перезапущена"
}

# Проверка конфигурации
verify_config() {
    print_status "Проверяю конфигурацию SSH..."
    
    if sshd -t; then
        print_status "Конфигурация SSH корректна"
    else
        print_error "Ошибка в конфигурации SSH"
        exit 1
    fi
}

# Основная функция
main() {
    print_status "Начинаю настройку SSH сервера"
    
    check_root
    backup_ssh_config
    configure_ssh_password
    verify_config
    
    # Запрос имени пользователя для установки пароля
    read -p "Введите имя пользователя для установки пароля: " username
    set_user_password "$username"
    
    restart_ssh
    
    print_status "Настройка завершена успешно!"
    print_warning "ВАЖНО: Убедитесь, что вы запомнили пароль!"
    print_warning "Рекомендуется проверить подключение с другой сессии перед закрытием текущей"
}

# Обработка аргументов командной строки
while [[ $# -gt 0 ]]; do
    case $1 in
        -u|--user)
            USERNAME="$2"
            shift 2
            ;;
        -h|--help)
            echo "Использование: $0 [-u username]"
            echo "  -u, --user    Указать имя пользователя"
            echo "  -h, --help    Показать справку"
            exit 0
            ;;
        *)
            print_error "Неизвестный аргумент: $1"
            exit 1
            ;;
    esac
done

# Запуск основной функции
main