<?php
/**
 * Endpoint d'envoi d'emails pour Sunlog Conseil
 * Ce fichier doit être déployé sur le serveur https://sunlog-conseil.fr/api/
 */

// Configuration
define('API_KEY', 'C0nse!l2025!');
define('SMTP_HOST', 'smtp.gmail.com');
define('SMTP_PORT', 587);
define('SMTP_USERNAME', 'rimbelabadia1234@gmail.com');
define('SMTP_PASSWORD', 'gvbcjcrenidpueqo');  // Mot de passe d'application Gmail
// IMPORTANT: Gmail exige que FROM_EMAIL soit la même adresse que SMTP_USERNAME
// Sinon l'email sera rejeté ou marqué comme spam
define('FROM_EMAIL', 'rimbelabadia1234@gmail.com');
define('FROM_NAME', 'Sunlog Conseil');

// Headers CORS pour permettre les appels depuis l'application
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');
header('Content-Type: application/json; charset=utf-8');

// Répondre aux requêtes OPTIONS (preflight)
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

// Fonction de log
function log_error($message) {
    $logFile = __DIR__ . '/send_mail_errors.log';
    $timestamp = date('Y-m-d H:i:s');
    file_put_contents($logFile, "[$timestamp] $message\n", FILE_APPEND);
}

// Fonction de réponse JSON
function json_response($success, $message, $httpCode = 200) {
    http_response_code($httpCode);
    echo json_encode([
        'success' => $success,
        'message' => $message,
        'timestamp' => date('c')
    ], JSON_UNESCAPED_UNICODE);
    exit;
}

// Vérifier que c'est une requête POST
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_response(false, 'Method not allowed. Use POST.', 405);
}

// Récupérer les paramètres
$apiKey = $_POST['api_key'] ?? '';
$to = $_POST['to'] ?? '';
$subject = $_POST['subject'] ?? '';
$text = $_POST['text'] ?? '';
$html = $_POST['html'] ?? null;

// Validation API Key
if ($apiKey !== API_KEY) {
    log_error("API key invalide: $apiKey");
    json_response(false, 'Invalid API key', 401);
}

// Validation des champs requis
if (empty($to) || empty($subject) || empty($text)) {
    json_response(false, 'Missing required fields: to, subject, text', 400);
}

// Validation de l'email destinataire
if (!filter_var($to, FILTER_VALIDATE_EMAIL)) {
    json_response(false, 'Invalid email address', 400);
}

// Charger PHPMailer si disponible via Composer
if (file_exists(__DIR__ . '/vendor/autoload.php')) {
    require_once __DIR__ . '/vendor/autoload.php';
    
    // Utiliser les classes PHPMailer
    $mail = new \PHPMailer\PHPMailer\PHPMailer(true);
    
    try {
        // Configuration SMTP
        $mail->isSMTP();
        $mail->Host = SMTP_HOST;
        $mail->SMTPAuth = true;
        $mail->Username = SMTP_USERNAME;
        $mail->Password = SMTP_PASSWORD;
        $mail->SMTPSecure = \PHPMailer\PHPMailer\PHPMailer::ENCRYPTION_STARTTLS;
        $mail->Port = SMTP_PORT;
        $mail->CharSet = 'UTF-8';
        
        // Debug SMTP (décommenter pour tester)
        // $mail->SMTPDebug = 2;
        
        // Destinataires - IMPORTANT: utiliser l'adresse Gmail comme expéditeur
        $mail->setFrom(SMTP_USERNAME, FROM_NAME);  // Utiliser SMTP_USERNAME, pas FROM_EMAIL personnalisé
        $mail->addReplyTo(SMTP_USERNAME, FROM_NAME);
        $mail->addAddress($to);
        
        // Contenu
        $mail->Subject = $subject;
        
        if ($html) {
            $mail->isHTML(true);
            $mail->Body = $html;
            $mail->AltBody = $text;
        } else {
            $mail->isHTML(false);
            $mail->Body = $text;
        }
        
        // Envoyer
        $mail->send();
        
        log_error("✅ Email envoyé avec succès à $to - Sujet: $subject");
        json_response(true, 'Email sent successfully');
        
    } catch (\PHPMailer\PHPMailer\Exception $e) {
        log_error("❌ PHPMailer error to $to: " . $mail->ErrorInfo);
        json_response(false, "Email sending failed: {$mail->ErrorInfo}", 500);
    } catch (\Exception $e) {
        log_error("❌ General error to $to: " . $e->getMessage());
        json_response(false, "Email sending failed: {$e->getMessage()}", 500);
    }
    
} else {
    // Fallback: utiliser mail() natif de PHP (moins fiable)
    log_error("PHPMailer non disponible, utilisation de mail() natif");
    
    $headers = "From: " . FROM_NAME . " <" . FROM_EMAIL . ">\r\n";
    $headers .= "Reply-To: " . FROM_EMAIL . "\r\n";
    $headers .= "X-Mailer: PHP/" . phpversion() . "\r\n";
    $headers .= "MIME-Version: 1.0\r\n";
    
    if ($html) {
        $headers .= "Content-Type: text/html; charset=UTF-8\r\n";
        $message = $html;
    } else {
        $headers .= "Content-Type: text/plain; charset=UTF-8\r\n";
        $message = $text;
    }
    
    if (mail($to, $subject, $message, $headers)) {
        log_error("Email envoyé via mail() natif à $to");
        json_response(true, 'Email sent successfully (using PHP mail)');
    } else {
        log_error("mail() failed to send to $to");
        json_response(false, 'Failed to send email', 500);
    }
}

// URL de l'API d'envoi d'email (à utiliser dans l'application cliente)
// static const String _emailApiUrl = 'https://votre-domaine.com/api/send_mail_simple.php';
