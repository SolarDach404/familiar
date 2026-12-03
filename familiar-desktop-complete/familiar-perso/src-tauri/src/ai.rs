// Assistant IA : les requêtes partent d'ici (pas du navigateur intégré), ce qui évite les blocages
// de sécurité (CORS) et garde la clé API hors de la page. Trois « cerveaux » :
//   ollama : modèle local (http://127.0.0.1:11434 par défaut)
//   gemini : API Google, adresse fixe, clé gratuite
//   openai : tout service compatible OpenAI (LM Studio, OpenAI, OpenRouter...), adresse et clé au choix
//   anthropic : API Claude (clé payante)
// La page tente d'abord un flux direct (fetch) ; ces fonctions servent de secours sans CORS.
use serde::Deserialize;
use serde_json::{json, Value};
use std::time::Duration;

#[derive(Deserialize)]
pub struct Msg {
    role: String,
    content: String,
}

const GEMINI: &str = "https://generativelanguage.googleapis.com/v1beta";

fn client() -> Result<reqwest::Client, String> {
    reqwest::Client::builder()
        .timeout(Duration::from_secs(180))
        .build()
        .map_err(|e| e.to_string())
}

fn clean_base(url: &str) -> Result<String, String> {
    let u = url.trim().trim_end_matches('/');
    if !(u.starts_with("http://") || u.starts_with("https://")) || u.len() > 200 || u.chars().any(|c| c.is_whitespace() || c == '"') {
        return Err("Adresse invalide (elle doit commencer par http:// ou https://)".into());
    }
    Ok(u.to_string())
}

fn clean_model(m: &str) -> Result<String, String> {
    let m = m.trim().trim_start_matches("models/");
    if m.is_empty() || m.len() > 120 || !m.chars().all(|c| c.is_ascii_alphanumeric() || ".-_:/".contains(c)) {
        return Err("Nom de modèle invalide".into());
    }
    Ok(m.to_string())
}

fn net(e: reqwest::Error) -> String {
    if e.is_connect() || e.is_timeout() {
        "Impossible de joindre l'IA. Si c'est Ollama ou LM Studio : est-il lancé ? Sinon vérifiez internet et l'adresse.".into()
    } else {
        e.to_string()
    }
}

async fn parse(r: reqwest::Response) -> Result<Value, String> {
    let st = r.status();
    let v: Value = r.json().await.unwrap_or(Value::Null);
    if !st.is_success() {
        let m = v["error"]["message"]
            .as_str()
            .or(v["error"].as_str())
            .unwrap_or("erreur inconnue");
        let hint = if st.as_u16() == 404 { " (modèle introuvable ? avec Ollama : ollama pull NOM)" } else { "" };
        return Err(format!("Erreur {} : {}{}", st.as_u16(), m, hint));
    }
    Ok(v)
}

pub async fn chat(provider: &str, base: &str, model: &str, key: &str, system: &str, msgs: &[Msg]) -> Result<String, String> {
    let c = client()?;
    let model = clean_model(model)?;
    let text = match provider {
        "ollama" => {
            let mut m = vec![json!({"role": "system", "content": system})];
            m.extend(msgs.iter().map(|x| json!({"role": x.role, "content": x.content})));
            let r = c
                .post(format!("{}/api/chat", clean_base(base)?))
                .json(&json!({"model": model, "messages": m, "stream": false}))
                .send()
                .await
                .map_err(net)?;
            parse(r).await?["message"]["content"].as_str().map(String::from)
        }
        "openai" => {
            let mut m = vec![json!({"role": "system", "content": system})];
            m.extend(msgs.iter().map(|x| json!({"role": x.role, "content": x.content})));
            let mut rq = c
                .post(format!("{}/chat/completions", clean_base(base)?))
                .json(&json!({"model": model, "messages": m}));
            if !key.trim().is_empty() {
                rq = rq.bearer_auth(key.trim());
            }
            let r = rq.send().await.map_err(net)?;
            parse(r).await?["choices"][0]["message"]["content"].as_str().map(String::from)
        }
        "gemini" => {
            if key.trim().is_empty() {
                return Err("Collez d'abord votre clé Gemini (réglages ⚙).".into());
            }
            let contents: Vec<Value> = msgs
                .iter()
                .map(|x| {
                    let role = if x.role == "assistant" { "model" } else { "user" };
                    json!({"role": role, "parts": [{"text": x.content}]})
                })
                .collect();
            let r = c
                .post(format!("{}/models/{}:generateContent", GEMINI, model))
                .header("x-goog-api-key", key.trim())
                .json(&json!({"system_instruction": {"parts": [{"text": system}]}, "contents": contents}))
                .send()
                .await
                .map_err(net)?;
            parse(r).await?["candidates"][0]["content"]["parts"][0]["text"].as_str().map(String::from)
        }
        "anthropic" => {
            if key.trim().is_empty() {
                return Err("Collez d'abord votre clé Anthropic (réglages ⚙).".into());
            }
            let b = if base.trim().is_empty() { "https://api.anthropic.com".to_string() } else { clean_base(base)? };
            let m: Vec<Value> = msgs.iter().map(|x| json!({"role": x.role, "content": x.content})).collect();
            let r = c
                .post(format!("{}/v1/messages", b))
                .header("x-api-key", key.trim())
                .header("anthropic-version", "2023-06-01")
                .json(&json!({"model": model, "max_tokens": 2048, "system": system, "messages": m}))
                .send()
                .await
                .map_err(net)?;
            parse(r).await?["content"][0]["text"].as_str().map(String::from)
        }
        _ => return Err("Cerveau inconnu".into()),
    };
    text.map(|t| t.trim().to_string()).filter(|t| !t.is_empty()).ok_or_else(|| "Réponse vide".to_string())
}

pub async fn models(provider: &str, base: &str, key: &str) -> Result<Vec<String>, String> {
    let c = client()?;
    let mut out: Vec<String> = vec![];
    match provider {
        "ollama" => {
            let r = c.get(format!("{}/api/tags", clean_base(base)?)).send().await.map_err(net)?;
            let v = parse(r).await?;
            for m in v["models"].as_array().into_iter().flatten() {
                if let Some(n) = m["name"].as_str() {
                    out.push(n.to_string());
                }
            }
        }
        "openai" => {
            let mut rq = c.get(format!("{}/models", clean_base(base)?));
            if !key.trim().is_empty() {
                rq = rq.bearer_auth(key.trim());
            }
            let v = parse(rq.send().await.map_err(net)?).await?;
            for m in v["data"].as_array().into_iter().flatten() {
                if let Some(n) = m["id"].as_str() {
                    out.push(n.to_string());
                }
            }
        }
        "gemini" => {
            if key.trim().is_empty() {
                return Err("Collez d'abord votre clé Gemini.".into());
            }
            let r = c
                .get(format!("{}/models?pageSize=200", GEMINI))
                .header("x-goog-api-key", key.trim())
                .send()
                .await
                .map_err(net)?;
            let v = parse(r).await?;
            for m in v["models"].as_array().into_iter().flatten() {
                let ok = m["supportedGenerationMethods"]
                    .as_array()
                    .map(|a| a.iter().any(|x| x == "generateContent"))
                    .unwrap_or(false);
                if let (true, Some(n)) = (ok, m["name"].as_str()) {
                    let n = n.trim_start_matches("models/");
                    let low = n.to_lowercase();
                    if low.starts_with("gemini") && !["embed", "image", "tts", "live", "audio", "robotics"].iter().any(|w| low.contains(w)) {
                        out.push(n.to_string());
                    }
                }
            }
        }
        "anthropic" => {
            if key.trim().is_empty() {
                return Err("Collez d'abord votre clé Anthropic.".into());
            }
            let b = if base.trim().is_empty() { "https://api.anthropic.com".to_string() } else { clean_base(base)? };
            let r = c
                .get(format!("{}/v1/models", b))
                .header("x-api-key", key.trim())
                .header("anthropic-version", "2023-06-01")
                .send()
                .await
                .map_err(net)?;
            let v = parse(r).await?;
            for m in v["data"].as_array().into_iter().flatten() {
                if let Some(n) = m["id"].as_str() {
                    out.push(n.to_string());
                }
            }
        }
        _ => return Err("Cerveau inconnu".into()),
    }
    out.sort();
    Ok(out)
}

/// Télécharge un calendrier .ics (https seulement, 2 Mo max). Passe par Rust : pas de blocage CORS dans la page.
pub async fn fetch_text(url: &str) -> Result<String, String> {
    let u = url.trim();
    if !u.starts_with("https://") || u.len() > 2000 || u.chars().any(|c| c.is_whitespace() || c == '"') {
        return Err("Adresse invalide (https:// uniquement).".into());
    }
    let c = reqwest::Client::builder().timeout(Duration::from_secs(20)).build().map_err(|e| e.to_string())?;
    let r = c.get(u).send().await.map_err(net)?;
    if !r.status().is_success() {
        return Err(format!("Le serveur a répondu {} (adresse secrète périmée ?).", r.status().as_u16()));
    }
    if r.content_length().unwrap_or(0) > 2_000_000 {
        return Err("Fichier trop volumineux (2 Mo max).".into());
    }
    let t = r.text().await.map_err(|e| e.to_string())?;
    if t.len() > 2_000_000 {
        return Err("Fichier trop volumineux (2 Mo max).".into());
    }
    Ok(t)
}
