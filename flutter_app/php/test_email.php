<?php
/**
 * Script de test pour vérifier l'envoi d'email via Gmail SMTP
 * Usage: php test_email.php votre-email@exemple.com
 */

// Charger PHPMailer
require_once __DIR__ . '/vendor/autoload.php';

use PHPMailer\PHPMailer\PHPMailer;
use PHPMailer\PHPMailer\SMTP;
use PHPMailer\PHPMailer\Exception;

// Configuration Gmail
$smtpUsername = 'rimbelabadia1234@gmail.com';
$smtpPassword = 'gvbcjcrenidpueqo';  // Mot de passe d'application

// Email destinataire (passé en argument ou par défaut)
$toEmail = $argv[1] ?? $smtpUsername;

echo "=== Test d'envoi d'email via Gmail SMTP ===\n\n";
echo "De: $smtpUsername\n";
echo "À: $toEmail\n\n";

$mail = new PHPMailer(true);

try {
    // Activer le debug SMTP
    $mail->SMTPDebug = SMTP::DEBUG_SERVER;
    
    // Configuration SMTP
    $mail->isSMTP();
    $mail->Host = 'smtp.gmail.com';
    $mail->SMTPAuth = true;
    $mail->Username = $smtpUsername;
    $mail->Password = $smtpPassword;
    $mail->SMTPSecure = PHPMailer::ENCRYPTION_STARTTLS;
    $mail->Port = 587;
    $mail->CharSet = 'UTF-8';
    
    // Destinataires
    $mail->setFrom($smtpUsername, 'Sunlog Conseil - Test');
    $mail->addAddress($toEmail);
    
    // Contenu
    $mail->isHTML(false);
    $mail->Subject = 'Test Email - Sunlog Conseil ' . date('Y-m-d H:i:s');
    $mail->Body = "Ceci est un email de test envoyé depuis le script PHP.\n\nDate: " . date('Y-m-d H:i:s') . "\n\nSi vous recevez cet email, la configuration SMTP fonctionne correctement !";
    
    // Envoyer
    $mail->send();
    
    echo "\n✅ EMAIL ENVOYÉ AVEC SUCCÈS !\n";
    echo "Vérifiez la boîte de réception de: $toEmail\n";
    
} catch (Exception $e) {
    echo "\n❌ ERREUR lors de l'envoi:\n";
    echo $mail->ErrorInfo . "\n";
}
